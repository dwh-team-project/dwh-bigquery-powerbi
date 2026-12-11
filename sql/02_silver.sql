ALTER SCHEMA `your-gcp-project.silver_firmax` SET OPTIONS (
  friendly_name = 'Silver – očištěná data',
  description   = 'Silver vrstva datového skladu Firmy X: očištěná, typově upravená a propojená data v dimenzionálním modelu (dimenze D_, fakta F_). Zdroj: bronze_firmax.',
  labels        = [('vrstva', 'silver'), ('projekt', 'firmax')]
);

-- D_datum -------------------------------------------------------------
CREATE OR REPLACE TABLE silver_firmax.D_datum
OPTIONS (
  friendly_name = 'Kalendář',
  description   = 'Časová dimenze po dnech. Hierarchie Rok → Kvartál → Měsíc → Den. Generováno v SQL (GENERATE_DATE_ARRAY).'
)
AS
WITH date_array AS (
  SELECT datum
  FROM UNNEST(GENERATE_DATE_ARRAY('2014-01-01', '2027-12-31', INTERVAL 1 DAY)) AS datum
)
SELECT
  CAST(datum AS DATE)                        AS datum,
  CAST(EXTRACT(DAY FROM datum) AS INT64)     AS den,
  CAST(EXTRACT(MONTH FROM datum) AS INT64)   AS mesic,
  CAST(FORMAT_DATE('%B', datum) AS STRING)   AS mesic_nazev,
  CAST(EXTRACT(QUARTER FROM datum) AS INT64) AS kvartal,
  CAST(EXTRACT(YEAR FROM datum) AS INT64)    AS rok
FROM date_array;

ALTER TABLE silver_firmax.D_datum
  ALTER COLUMN datum       SET OPTIONS (description = 'Kalendářní den – primární klíč.'),
  ALTER COLUMN den         SET OPTIONS (description = 'Den v měsíci (1–31).'),
  ALTER COLUMN mesic       SET OPTIONS (description = 'Číslo měsíce (1–12).'),
  ALTER COLUMN mesic_nazev SET OPTIONS (description = 'Název měsíce.'),
  ALTER COLUMN kvartal     SET OPTIONS (description = 'Kvartál (1–4).'),
  ALTER COLUMN rok         SET OPTIONS (description = 'Kalendářní rok.');


-- D_druh_operace ------------------------------------------------------
CREATE OR REPLACE TABLE silver_firmax.D_druh_operace
OPTIONS (
  friendly_name = 'Druh peněžní operace',
  description   = 'Druh peněžní operace × scénář (plán / skutečnost). Zdroj: pomOper, pomSkut + ručně doplněný příjem z kontraktu (idoper 6).'
)
AS
SELECT
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL(o.oper, ''), '|', IFNULL(t.skut, '')))) AS INT64) AS druh_key,
    CAST(o.idoper AS INT64) AS idoper,
    CAST(o.oper AS STRING) AS druh_operace,
    CAST(t.idskut AS INT64) AS idskut,
    CAST(t.skut AS STRING) AS skut
FROM `bronze_firmax.pomOper` o
CROSS JOIN `bronze_firmax.pomSkut` t

UNION ALL

SELECT
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Kontrakt', ''), '|', IFNULL('Skutečnost', '')))) AS INT64) AS druh_key,
    6 AS idoper,
    'Kontrakt' AS druh_operace,
    1 AS idskut,
    'Skutečnost' AS skut

UNION ALL

SELECT
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Kontrakt', ''), '|', IFNULL('Plán', '')))) AS INT64) AS druh_key,
    6 AS idoper,
    'Kontrakt' AS druh_operace,
    2 AS idskut,
    'Plán' AS skut;

ALTER TABLE silver_firmax.D_druh_operace
  ALTER COLUMN druh_key     SET OPTIONS (description = 'Primární klíč – hash kombinace druhu operace a scénáře.'),
  ALTER COLUMN idoper       SET OPTIONS (description = 'Kód druhu operace: 1 Nájem, 2 Zdroje, 3 Mzdy, 4 Osobní výdaje, 5 Režie, 6 Kontrakt (příjem).'),
  ALTER COLUMN druh_operace SET OPTIONS (description = 'Název druhu operace.'),
  ALTER COLUMN idskut       SET OPTIONS (description = 'Kód scénáře: 1 Skutečnost, 2 Plán.'),
  ALTER COLUMN skut         SET OPTIONS (description = 'Název scénáře: Skutečnost / Plán.');


-- D_stav_uhrady -------------------------------------------------------
CREATE OR REPLACE TABLE silver_firmax.D_stav_uhrady
OPTIONS (
  friendly_name = 'Stav úhrady faktury',
  description   = 'Junk dimenze: kombinace „zaplaceno“ × „zaplaceno včas“ (9 řádků). Zdroj: pomZaplaceno, pomVcas.'
)
AS
SELECT
    CAST(z.idzaplaceno AS INT64) * 10 + CAST(v.idvcas AS INT64) AS stav_uhrady_key,
    CAST(z.idzaplaceno AS INT64) AS idzaplaceno,
    CAST(v.idvcas AS INT64) AS idvcas,
    CAST(z.zaplaceno AS STRING) AS zaplaceno,
    CAST(v.vcas AS STRING) AS zaplaceno_vcas
FROM `bronze_firmax.pomZaplaceno` z
CROSS JOIN `bronze_firmax.pomVcas` v;

ALTER TABLE silver_firmax.D_stav_uhrady
  ALTER COLUMN stav_uhrady_key SET OPTIONS (description = 'Primární klíč = idzaplaceno * 10 + idvcas.'),
  ALTER COLUMN idzaplaceno     SET OPTIONS (description = 'Kód zaplacení: 0 Není relevantní, 1 Ano, 2 Ne.'),
  ALTER COLUMN idvcas          SET OPTIONS (description = 'Kód úhrady včas: 0 Není relevantní, 1 Ano, 2 Ne.'),
  ALTER COLUMN zaplaceno       SET OPTIONS (description = 'Zda je faktura zaplacená.'),
  ALTER COLUMN zaplaceno_vcas  SET OPTIONS (description = 'Zda byla faktura zaplacena do splatnosti.');


-- D_kategorie_zakaznika ------------------------------------------------
CREATE OR REPLACE TABLE silver_firmax.D_kategorie_zakaznika
OPTIONS (
  friendly_name = 'Cenová kategorie zákazníka',
  description   = 'Cenová kategorie zákazníka určující slevu z ceníku. Zdroj: t_kategorie_zakazniku.'
)
AS
SELECT
  idkat,
  Nazev           AS nazev,
  ROUND(Sleva, 4) AS sleva          -- podle schématu podíl (0.05 = 5 %)
FROM bronze_firmax.t_kategorie_zakazniku;

ALTER TABLE silver_firmax.D_kategorie_zakaznika
  ALTER COLUMN idkat SET OPTIONS (description = 'Primární klíč kategorie zákazníka.'),
  ALTER COLUMN nazev SET OPTIONS (description = 'Název kategorie: Normal, Malozákazník, Velkozákazník, VIP.'),
  ALTER COLUMN sleva SET OPTIONS (description = 'Sleva z ceníkové ceny jako podíl (0.05 = 5 %).');


-- D_typ_zdroje --------------------------------------------------------
CREATE OR REPLACE TABLE silver_firmax.D_typ_zdroje
OPTIONS (
  friendly_name = 'Typ zdroje',
  description   = 'Typ pronajímaného zdroje (stroj, auto, pracovní četa). Nadřazená úroveň D_zdroj. Zdroj: t_typy_zdroju.'
)
AS
SELECT
  idtypzdroje,
  Typ AS typ
FROM bronze_firmax.t_typy_zdroju;

ALTER TABLE silver_firmax.D_typ_zdroje
  ALTER COLUMN idtypzdroje SET OPTIONS (description = 'Primární klíč typu zdroje.'),
  ALTER COLUMN typ         SET OPTIONS (description = 'Název typu zdroje, např. Speciální stroj, Nákladní auto, Pracovní četa – zedníci.');


-- D_funkce ------------------------------------------------------------
CREATE OR REPLACE TABLE silver_firmax.D_funkce
OPTIONS (
  friendly_name = 'Funkce zaměstnanců',
  description   = 'Pracovní funkce zaměstnanců a jejich ohodnocení. Zdroj: t_funkce.'
)
AS
SELECT
  idfce,
  Nazev      AS nazev,
  Ohodnoceni AS ohodnoceni_kc
FROM bronze_firmax.t_funkce;

ALTER TABLE silver_firmax.D_funkce
  ALTER COLUMN idfce         SET OPTIONS (description = 'Primární klíč funkce.'),
  ALTER COLUMN nazev         SET OPTIONS (description = 'Název pracovní funkce, např. Obchodník, Řidič, Ředitel pobočky.'),
  ALTER COLUMN ohodnoceni_kc SET OPTIONS (description = 'Měsíční příplatek za výkon funkce v Kč, přičítá se k základnímu platu.');


-- D_zdroj -------------------------------------------------------------
CREATE OR REPLACE TABLE silver_firmax.D_zdroj
OPTIONS (
  friendly_name = 'Zdroj',
  description   = 'Pronajímané zdroje – stroje, auta a pracovní čety. Hierarchie Typ zdroje → Zdroj. Zdroj: t_zdroje.'
)
AS
SELECT
  idzdroje,
  Zkratka  AS zkratka,
  Nazev    AS nazev,
  Popis    AS popis,
  naklady  AS naklady_kc,
  cena     AS cena_kc,
  idtypzdroje
FROM bronze_firmax.t_zdroje;

ALTER TABLE silver_firmax.D_zdroj
  ALTER COLUMN idzdroje    SET OPTIONS (description = 'Primární klíč zdroje.'),
  ALTER COLUMN zkratka     SET OPTIONS (description = 'Krátký interní kód zdroje.'),
  ALTER COLUMN nazev       SET OPTIONS (description = 'Název zdroje, např. bagr Béďa 2.'),
  ALTER COLUMN popis       SET OPTIONS (description = 'Doplňující popis zdroje (model, určení).'),
  ALTER COLUMN naklady_kc  SET OPTIONS (description = 'Ceníkové náklady Firmy X na zdroj za jedno období pronájmu v Kč.'),
  ALTER COLUMN cena_kc     SET OPTIONS (description = 'Ceníková cena pronájmu zákazníkovi za jedno období v Kč (před slevou).'),
  ALTER COLUMN idtypzdroje SET OPTIONS (description = 'Cizí klíč na D_typ_zdroje.');


-- D_geo_pobocka -------------------------------------------------------
CREATE OR REPLACE TABLE silver_firmax.D_geo_pobocka
OPTIONS (
  friendly_name = 'Geografie pobočky',
  description   = 'Adresy poboček s okresem a krajem (1 řádek = 1 adresa). Zdroj: t_pobocky + t_PSC, t_Okresy, t_Kraje.'
)
AS
WITH unique_addresses AS (
    SELECT DISTINCT
        TRIM(Ulice) AS ulice,
        TRIM(Mesto) AS mesto,
        TRIM(CAST(PSC AS STRING)) AS psc
    FROM `bronze_firmax.t_pobocky`
)
SELECT
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL(a.ulice, ''), '|', IFNULL(a.mesto, ''), '|', IFNULL(a.psc, '')))) AS INT64) AS geo_pobocka_key,
    CAST(a.ulice AS STRING) AS ulice,
    CAST(a.mesto AS STRING) AS mesto,
    CAST(a.psc AS STRING) AS psc,
    CAST(o.Okres AS STRING) AS okres,
    CAST(k.Kraj AS STRING) AS kraj
FROM unique_addresses a
LEFT JOIN `bronze_firmax.t_PSC` psc_ref ON a.psc = CAST(psc_ref.PSC AS STRING)
LEFT JOIN `bronze_firmax.t_Okresy` o ON psc_ref.idokres = o.idokres
LEFT JOIN `bronze_firmax.t_Kraje` k ON o.idkraj = k.idkraj;

ALTER TABLE silver_firmax.D_geo_pobocka
  ALTER COLUMN geo_pobocka_key SET OPTIONS (description = 'Primární klíč adresy (hash ulice, města a PSČ).'),
  ALTER COLUMN ulice           SET OPTIONS (description = 'Ulice a číslo popisné.'),
  ALTER COLUMN mesto           SET OPTIONS (description = 'Město.'),
  ALTER COLUMN psc             SET OPTIONS (description = 'Poštovní směrovací číslo.'),
  ALTER COLUMN okres           SET OPTIONS (description = 'Okres podle PSČ.'),
  ALTER COLUMN kraj            SET OPTIONS (description = 'Kraj podle okresu.');


-- D_pobocka -----------------------------------------------------------
CREATE OR REPLACE TABLE silver_firmax.D_pobocka
OPTIONS (
  friendly_name = 'Pobočka',
  description   = 'Centrála a 5 poboček Firmy X. Zdroj: t_pobocky.'
)
AS
SELECT
    CAST(p.idpob AS INT64) AS idpob,
    CAST(p.Zkratka AS STRING) AS zkratka,
    CAST(p.Nazev AS STRING) AS nazev,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL(TRIM(p.Ulice), ''), '|', IFNULL(TRIM(p.Mesto), ''), '|', IFNULL(TRIM(CAST(p.PSC AS STRING)), '')))) AS INT64) AS geo_pobocka_key,
    CAST(p.Najem AS NUMERIC) AS najem_kc
FROM `bronze_firmax.t_pobocky` p;

ALTER TABLE silver_firmax.D_pobocka
  ALTER COLUMN idpob           SET OPTIONS (description = 'Primární klíč pobočky.'),
  ALTER COLUMN zkratka         SET OPTIONS (description = 'Zkrácený název pobočky.'),
  ALTER COLUMN nazev           SET OPTIONS (description = 'Celý název pobočky.'),
  ALTER COLUMN geo_pobocka_key SET OPTIONS (description = 'Cizí klíč na D_geo_pobocka – adresa pobočky.'),
  ALTER COLUMN najem_kc        SET OPTIONS (description = 'Měsíční nájem pobočky v Kč (0 = vlastní prostory).');


-- D_zamestnanec -------------------------------------------------------
-- SCD typ 1
CREATE OR REPLACE TABLE silver_firmax.D_zamestnanec
OPTIONS (
  friendly_name = 'Zaměstnanec',
  description   = 'Zaměstnanci Firmy X (SCD1 – zdroj obsahuje jen aktuální stav, změny se přepisují). 1 řádek = 1 zaměstnanec. Hierarchie Pobočka → Funkce → Zaměstnanec. Zdroj: t_zamestnanci.'
)
AS
SELECT
    CAST(z.idzam AS INT64) AS idzam,
    CAST(z.Prijmeni AS STRING) AS prijmeni,
    CAST(z.Jmeno AS STRING) AS jmeno,
    CAST(z.Titul AS STRING) AS titul,
    CAST(z.Plat AS NUMERIC) AS plat_kc,
    CAST(z.Nadrizeny AS INT64) AS nadrizeny_idzam,
    CAST(z.idfce AS INT64) AS idfce,
    CAST(z.idpob AS INT64) AS idpob
FROM `bronze_firmax.t_zamestnanci` z;

ALTER TABLE silver_firmax.D_zamestnanec
  ALTER COLUMN idzam           SET OPTIONS (description = 'Primární klíč zaměstnance ze zdrojového systému.'),
  ALTER COLUMN prijmeni        SET OPTIONS (description = 'Příjmení.'),
  ALTER COLUMN jmeno           SET OPTIONS (description = 'Jméno.'),
  ALTER COLUMN titul           SET OPTIONS (description = 'Akademický titul.'),
  ALTER COLUMN plat_kc         SET OPTIONS (description = 'Základní měsíční plat v Kč (bez ohodnocení funkce).'),
  ALTER COLUMN nadrizeny_idzam SET OPTIONS (description = 'idzam nadřízeného zaměstnance.'),
  ALTER COLUMN idfce           SET OPTIONS (description = 'Cizí klíč na D_funkce.'),
  ALTER COLUMN idpob           SET OPTIONS (description = 'Cizí klíč na D_pobocka.');

-- D_geo_zakaznik ------------------------------------------------------
CREATE OR REPLACE TABLE silver_firmax.D_geo_zakaznik
OPTIONS (
  friendly_name = 'Geografie zákazníka',
  description   = 'Adresy zákazníků s okresem a krajem (1 řádek = 1 adresa) ze všech tří tabulek zákazníků. Zdroj: t_zakaznici + snímky + t_PSC, t_Okresy, t_Kraje.'
)
AS
WITH adresy AS (
  SELECT Ulice, Mesto, PSC FROM bronze_firmax.t_zakaznici
  UNION DISTINCT
  SELECT Ulice, Mesto, PSC FROM `bronze_firmax.t_zakaznici_2025-12-31`
  UNION DISTINCT
  SELECT Ulice, Mesto, PSC FROM `bronze_firmax.t_zakaznici_2026-08-31`
)
SELECT
  FARM_FINGERPRINT(CONCAT(IFNULL(a.Ulice, ''), '|', IFNULL(a.Mesto, ''), '|', IFNULL(CAST(a.PSC AS STRING), ''))) AS geo_zakaznik_key,
  TRIM(a.Ulice)               AS ulice,
  TRIM(a.Mesto)               AS mesto,
  TRIM(CAST(a.PSC AS STRING)) AS psc,
  TRIM(o.Okres)               AS okres,
  TRIM(k.Kraj)                AS kraj
FROM adresy a
LEFT JOIN bronze_firmax.t_PSC    p ON TRIM(CAST(a.PSC AS STRING)) = TRIM(CAST(p.PSC AS STRING))
LEFT JOIN bronze_firmax.t_Okresy o ON p.idokres = o.idokres
LEFT JOIN bronze_firmax.t_Kraje  k ON o.idkraj  = k.idkraj;

ALTER TABLE silver_firmax.D_geo_zakaznik
  ALTER COLUMN geo_zakaznik_key SET OPTIONS (description = 'Primární klíč adresy (hash ulice, města a PSČ).'),
  ALTER COLUMN ulice            SET OPTIONS (description = 'Ulice a číslo popisné.'),
  ALTER COLUMN mesto            SET OPTIONS (description = 'Město.'),
  ALTER COLUMN psc              SET OPTIONS (description = 'Poštovní směrovací číslo.'),
  ALTER COLUMN okres            SET OPTIONS (description = 'Okres podle PSČ.'),
  ALTER COLUMN kraj             SET OPTIONS (description = 'Kraj podle okresu.');


-- D_zakaznik (SCD2) ---------------------------------------------------
CREATE OR REPLACE TABLE silver_firmax.D_zakaznik
OPTIONS (
  friendly_name = 'Zákazník',
  description   = 'Zákazníci Firmy X (SCD2 ze snímků: původní stav, 31. 12. 2025, 31. 8. 2026). Zákazník, který z dalšího snímku zmizel, má verzi ukončenou (ukončená spolupráce). Zdroj: t_zakaznici, t_zakaznici_2025-12-31, t_zakaznici_2026-08-31.'
)
AS
WITH vsechny_snapshoty AS (
    SELECT idzak, ICO, Nazev, Kredit, idkat, Ulice, Mesto, PSC, idzam,
           DATE('1900-01-01') AS datum_snimku
    FROM `bronze_firmax.t_zakaznici`

    UNION ALL
    SELECT idzak, ICO, Nazev, Kredit, idkat, Ulice, Mesto, PSC, idzam,
           DATE('2025-12-31') AS datum_snimku
    FROM `bronze_firmax.t_zakaznici_2025-12-31`

    UNION ALL
    SELECT idzak, ICO, Nazev, Kredit, idkat, Ulice, Mesto, PSC, idzam,
           DATE('2026-08-31') AS datum_snimku
    FROM `bronze_firmax.t_zakaznici_2026-08-31`
),
scd2_logika AS (
    SELECT
        *,
        LEAD(datum_snimku) OVER(PARTITION BY idzak ORDER BY datum_snimku) AS dalsi_datum_zmeny,
        ROW_NUMBER()       OVER(PARTITION BY idzak ORDER BY datum_snimku) AS cislo_verze
    FROM vsechny_snapshoty
)
SELECT
    FARM_FINGERPRINT(CONCAT(CAST(s.idzak AS STRING), '|', CAST(s.datum_snimku AS STRING))) AS zakaznik_key,
    s.idzak,
    s.ICO AS ico,
    s.Nazev AS nazev,
    FARM_FINGERPRINT(CONCAT(IFNULL(s.Ulice, ''), '|', IFNULL(s.Mesto, ''), '|', IFNULL(CAST(s.PSC AS STRING), ''))) AS geo_zakaznik_key,
    s.Kredit AS kredit,
    s.idkat AS idkat,
    s.idzam AS obchodnik_key,
    IF(s.cislo_verze = 1, DATE('1900-01-01'), s.datum_snimku) AS platny_od,
    COALESCE(
      DATE_SUB(s.dalsi_datum_zmeny, INTERVAL 1 DAY),
      CASE s.datum_snimku
        WHEN DATE('1900-01-01') THEN DATE('2025-12-30')
        WHEN DATE('2025-12-31') THEN DATE('2026-08-30')
        ELSE DATE('9999-12-31')
      END) AS platny_do,
    (s.dalsi_datum_zmeny IS NULL AND s.datum_snimku = DATE('2026-08-31')) AS aktualni
FROM scd2_logika s;

ALTER TABLE silver_firmax.D_zakaznik
  ALTER COLUMN zakaznik_key     SET OPTIONS (description = 'Primární klíč verze zákazníka (surrogate key).'),
  ALTER COLUMN idzak            SET OPTIONS (description = 'Business klíč zákazníka ze zdrojového systému.'),
  ALTER COLUMN ico              SET OPTIONS (description = 'IČO zákazníka.'),
  ALTER COLUMN nazev            SET OPTIONS (description = 'Název zákazníka.'),
  ALTER COLUMN geo_zakaznik_key SET OPTIONS (description = 'Cizí klíč na D_geo_zakaznik – adresa zákazníka.'),
  ALTER COLUMN kredit           SET OPTIONS (description = 'Kreditní limit zákazníka v Kč.'),
  ALTER COLUMN idkat            SET OPTIONS (description = 'Cizí klíč na D_kategorie_zakaznika – cenová kategorie.'),
  ALTER COLUMN obchodnik_key    SET OPTIONS (description = 'Cizí klíč na D_zamestnanec – odpovědný obchodník.'),
  ALTER COLUMN platny_od        SET OPTIONS (description = 'Začátek platnosti verze (1900-01-01 = od počátku).'),
  ALTER COLUMN platny_do        SET OPTIONS (description = 'Konec platnosti verze (9999-12-31 = platí dosud).'),
  ALTER COLUMN aktualni         SET OPTIONS (description = 'TRUE = aktuální verze zákazníka (je v posledním snímku).');

--KYC 
CREATE OR REPLACE TABLE silver_firmax.D_kyc_zakaznik
OPTIONS (
  friendly_name = 'KYC prověrka zákazníka',
  description   = 'Výsledek KYC/AML prověrky všech zákazníků proti konsolidovanému sankčnímu seznamu EU (nařízení 269/2014, příloha I). 1 řádek = 1 zákazník. Shoda = shoda celých slov názvu zákazníka se jménem nebo aliasem ze seznamu. Potenciálně rizikový = bez IČO nebo se zahraniční adresou. Zdroj: D_zakaznik, D_geo_zakaznik, bronze sanction_list.'
)
AS
WITH
-- 1) zákazníci (nejnovější verze) + příznak rizikovosti
zak AS (
  SELECT
    z.idzak, z.nazev,
    (z.ico IS NULL OR z.ico = 0 OR IFNULL(STRPOS(g.mesto, '('), 0) > 0) AS je_rizikovy
  FROM silver_firmax.D_zakaznik z
  LEFT JOIN silver_firmax.D_geo_zakaznik g ON g.geo_zakaznik_key = z.geo_zakaznik_key
  QUALIFY ROW_NUMBER() OVER (PARTITION BY z.idzak ORDER BY z.platny_od DESC) = 1
),
-- 2) názvy zákazníků a jména ze seznamu rozdělená na slova (od 3 písmen); n = počet slov
slova_zak AS (
  SELECT idzak, slovo, COUNT(*) OVER (PARTITION BY idzak) AS n
  FROM (SELECT DISTINCT idzak, slovo FROM zak, UNNEST(REGEXP_EXTRACT_ALL(UPPER(nazev), r'\p{L}{3,}')) slovo
        WHERE slovo NOT IN ('SPOL', 'PJSC'))
),
slova_sez AS (
  SELECT name, jmeno, slovo, COUNT(*) OVER (PARTITION BY name, jmeno) AS n
  FROM (SELECT DISTINCT name, jmeno, slovo FROM bronze_firmax.sanction_list,
          UNNEST(SPLIT(CONCAT(name, ';', IFNULL(aliases, '')), ';')) jmeno,
          UNNEST(REGEXP_EXTRACT_ALL(UPPER(jmeno), r'\p{L}{3,}')) slovo
        WHERE slovo NOT IN ('SPOL', 'PJSC'))
),
-- 3) shoda = společná slova pokryjí celý název zákazníka, nebo celé jméno ze seznamu (aspoň 2 slova)
shody AS (
  SELECT z.idzak, s.name AS sankce_shoda
  FROM slova_zak z JOIN slova_sez s USING (slovo)
  GROUP BY z.idzak, z.n, s.name, s.jmeno, s.n
  HAVING COUNT(*) = z.n OR (COUNT(*) = s.n AND s.n >= 2)
  QUALIFY ROW_NUMBER() OVER (PARTITION BY z.idzak) = 1
)

SELECT
  z.idzak,
  z.je_rizikovy,
  sh.sankce_shoda,
  CASE
    WHEN sh.sankce_shoda IS NOT NULL THEN 'Shoda se sankčním seznamem'
    WHEN z.je_rizikovy               THEN 'Potenciálně rizikový'
    ELSE                                  'Bez rizika'
  END            AS kyc_stav,
  CURRENT_DATE() AS datum_kontroly
FROM zak z
LEFT JOIN shody sh USING (idzak);

ALTER TABLE silver_firmax.D_kyc_zakaznik
  ALTER COLUMN idzak          SET OPTIONS (description = 'Primární klíč – business klíč zákazníka (idzak).'),
  ALTER COLUMN je_rizikovy    SET OPTIONS (description = 'TRUE = zákazník bez IČO nebo se zahraniční adresou.'),
  ALTER COLUMN sankce_shoda   SET OPTIONS (description = 'Jméno subjektu ze sankčního seznamu EU, se kterým se zákazník shoduje; NULL = bez shody.'),
  ALTER COLUMN kyc_stav       SET OPTIONS (description = 'Výsledek prověrky: Shoda se sankčním seznamem / Potenciálně rizikový / Bez rizika.'),
  ALTER COLUMN datum_kontroly SET OPTIONS (description = 'Datum provedení prověrky.');

-- F_kontrakt ---------------------------------------
CREATE OR REPLACE TABLE silver_firmax.F_kontrakt
OPTIONS (
  friendly_name = 'Kontrakty',
  description   = '1 řádek = 1 kontrakt (faktura 0..1, hodnocení 0..1). Zdroj: t_kontrakty, t_faktury_vydane, t_spokojenost. Prohozené sloupce data vystavení a splatnosti jsou opraveny.'
)
AS
SELECT
  k.idkontr,
  fv.idfaktury,
  z.zakaznik_key,
  zam.idpob,
  z.obchodnik_key AS idzam,
  k.idzdroje,
  IF(fv.idzaplaceno IS NULL, NULL, fv.idzaplaceno * 10 + fv.idvcas) AS stav_uhrady_key,
  DATE(k.datumod) AS datum_od,
  DATE(k.datumdo) AS datum_do,
  DATE(fv.dat_splatnosti) AS datum_vystaveni,     -- ve zdroji prohozené
  DATE(fv.dat_vystaveni) AS datum_splatnosti,     -- ve zdroji prohozené
  DATE(fv.dat_zaplaceno) AS datum_zaplaceni,
  DATE(s.datum) AS datum_hodnoceni,
  ROUND(k.cena_celkem, 2) AS cena_kontraktu_kc,
  ROUND(fv.cena_celkem, 2) AS fakturovano_kc,

  CASE
    WHEN fv.idzaplaceno = 1 AND DATE(fv.dat_zaplaceno) > DATE(fv.dat_vystaveni)
      THEN DATE_DIFF(DATE(fv.dat_zaplaceno), DATE(fv.dat_vystaveni), DAY)
    WHEN (fv.idzaplaceno = 2 OR fv.idzaplaceno IS NULL) AND CURRENT_DATE() > DATE(fv.dat_vystaveni)
      THEN DATE_DIFF(CURRENT_DATE(), DATE(fv.dat_vystaveni), DAY)
    ELSE NULL
  END AS dny_zpozdeni,
  s.nps
FROM bronze_firmax.t_kontrakty k
LEFT JOIN bronze_firmax.t_faktury_vydane fv
  ON k.idkontr = fv.idkontr
LEFT JOIN silver_firmax.D_zakaznik z
  ON k.idzak = z.idzak
 AND DATE(k.datumod) BETWEEN z.platny_od AND z.platny_do
LEFT JOIN silver_firmax.D_zamestnanec zam
  ON zam.idzam = z.obchodnik_key
LEFT JOIN bronze_firmax.t_spokojenost s
  ON k.idkontr = s.idkontr;

ALTER TABLE silver_firmax.F_kontrakt
  ALTER COLUMN idkontr           SET OPTIONS (description = 'Primární klíč – číslo kontraktu.'),
  ALTER COLUMN idfaktury         SET OPTIONS (description = 'Číslo faktury; NULL = kontrakt zatím nefakturován.'),
  ALTER COLUMN zakaznik_key      SET OPTIONS (description = 'Cizí klíč na D_zakaznik – verze zákazníka platná k začátku kontraktu.'),
  ALTER COLUMN idpob             SET OPTIONS (description = 'Cizí klíč na D_pobocka – pobočka obchodníka zákazníka (odvozeno).'),
  ALTER COLUMN idzam   SET OPTIONS (description = 'Cizí klíč na D_zamestnanec – obchodník zákazníka (odvozeno).'),
  ALTER COLUMN idzdroje          SET OPTIONS (description = 'Cizí klíč na D_zdroj – pronajatý zdroj.'),
  ALTER COLUMN stav_uhrady_key   SET OPTIONS (description = 'Cizí klíč na D_stav_uhrady; NULL = bez faktury.'),
  ALTER COLUMN datum_od          SET OPTIONS (description = 'Začátek pronájmu.'),
  ALTER COLUMN datum_do          SET OPTIONS (description = 'Konec pronájmu.'),
  ALTER COLUMN datum_vystaveni   SET OPTIONS (description = 'Datum vystavení faktury (ve zdroji sloupec dat_splatnosti – prohozené).'),
  ALTER COLUMN datum_splatnosti  SET OPTIONS (description = 'Datum splatnosti faktury (ve zdroji sloupec dat_vystaveni – prohozené).'),
  ALTER COLUMN datum_zaplaceni   SET OPTIONS (description = 'Datum skutečné úhrady faktury.'),
  ALTER COLUMN datum_hodnoceni   SET OPTIONS (description = 'Datum hodnocení spokojenosti.'),
  ALTER COLUMN cena_kontraktu_kc SET OPTIONS (description = 'Cena sjednaná v kontraktu v Kč.'),
  ALTER COLUMN fakturovano_kc    SET OPTIONS (description = 'Fakturovaná částka v Kč.'),
  ALTER COLUMN dny_zpozdeni      SET OPTIONS (description = 'Počet dní po splatnosti (u nezaplacených k dnešku); NULL = zaplaceno včas, není relevantní nebo bez faktury.'),
  ALTER COLUMN nps               SET OPTIONS (description = 'Hodnocení spokojenosti zákazníkem na škále 1–10.');


-- F_cashflow
CREATE OR REPLACE TABLE silver_firmax.F_cashflow
OPTIONS (
  friendly_name = 'Peněžní toky',
  description   = '1 řádek = 1 účetní doklad. UNION 6 tabulek plánu (kniha závazků a pohledávek) a 6 tabulek skutečnosti (peněžní deník) včetně mezd. Zákazník kontraktu je doplněn ze zdrojové tabulky t_kontrakty.'
)
AS
WITH plany_a_skutecnost AS (
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Režie', ''), '|', IFNULL('Plán', '')))) AS INT64) AS druh_key,
    CAST(NULL AS INT64) AS idkontr,
    CAST(NULL AS INT64) AS idzdroje,
    CAST(NULL AS INT64) AS idzam,
    CAST(realizovano AS STRING) AS realizovano,
    CAST (NULL AS INT64) AS idrefpol
  FROM bronze_firmax.t_vydaje_rezie_plan
  UNION ALL
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Režie', ''), '|', IFNULL('Skutečnost', '')))) AS INT64) AS druh_key,
    CAST(NULL AS INT64) AS idkontr,
    CAST(NULL AS INT64) AS idzdroje,
    CAST(NULL AS INT64) AS idzam,
    CAST(NULL AS STRING) AS realizovano,
    CAST (idrefpol AS INT64) AS idrefpol
  FROM bronze_firmax.t_vydaje_rezie_skutecnost
  UNION ALL
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    CAST(NULL AS INT64) AS idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Zdroje', ''), '|', IFNULL('Plán', '')))) AS INT64) AS druh_key,
    idkontr,
    idzdroje,
    CAST(NULL AS INT64) AS idzam,
    CAST(realizovano AS STRING) AS realizovano,
    CAST (NULL AS INT64) AS idrefpol
  FROM bronze_firmax.t_vydaje_zdroje_plan
  UNION ALL
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    CAST(NULL AS INT64) AS idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Zdroje', ''), '|', IFNULL('Skutečnost', '')))) AS INT64) AS druh_key,
    idkontr,
    idzdroje,
    CAST(NULL AS INT64) AS idzam,
    CAST(NULL AS STRING) AS realizovano,
    CAST (idrefpol AS INT64) AS idrefpol
  FROM bronze_firmax.t_vydaje_zdroje_skutecnost
  UNION ALL
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    CAST(NULL AS INT64) AS idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Mzdy', ''), '|', IFNULL('Plán', '')))) AS INT64) AS druh_key,
    CAST(NULL AS INT64) AS idkontr,
    CAST(NULL AS INT64) AS idzdroje,
    idzam,
    CAST(realizovano AS STRING) AS realizovano,
    CAST (NULL AS INT64) AS idrefpol
  FROM bronze_firmax.t_vydaje_mzdy_plan
  UNION ALL
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    CAST(NULL AS INT64) AS idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Mzdy', ''), '|', IFNULL('Skutečnost', '')))) AS INT64) AS druh_key,
    CAST(NULL AS INT64) AS idkontr,
    CAST(NULL AS INT64) AS idzdroje,
    idzam,
    CAST(NULL AS STRING) AS realizovano,
    CAST (idrefpol AS INT64) AS idrefpol
  FROM bronze_firmax.t_vydaje_mzdy_skutecnost
  UNION ALL
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Nájem', ''), '|', IFNULL('Plán', '')))) AS INT64) AS druh_key,
    CAST(NULL AS INT64) AS idkontr,
    CAST(NULL AS INT64) AS idzdroje,
    CAST(NULL AS INT64) AS idzam,
    CAST(realizovano AS STRING) AS realizovano,
    CAST (NULL AS INT64) AS idrefpol
  FROM bronze_firmax.t_vydaje_najem_plan
  UNION ALL
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Nájem', ''), '|', IFNULL('Skutečnost', '')))) AS INT64) AS druh_key,
    CAST(NULL AS INT64) AS idkontr,
    CAST(NULL AS INT64) AS idzdroje,
    CAST(NULL AS INT64) AS idzam,
    CAST(NULL AS STRING) AS realizovano,
    CAST (idrefpol AS INT64) AS idrefpol
  FROM bronze_firmax.t_vydaje_najem_skutecnost
  UNION ALL
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    CAST(NULL AS INT64) AS idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Osobní výdaje', ''), '|', IFNULL('Plán', '')))) AS INT64) AS druh_key,
    CAST(NULL AS INT64) AS idkontr,
    CAST(NULL AS INT64) AS idzdroje,
    idzam,
    CAST(realizovano AS STRING) AS realizovano,
    CAST (NULL AS INT64) AS idrefpol
  FROM bronze_firmax.t_vydaje_osobni_plan
  UNION ALL
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    CAST(NULL AS INT64) AS idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Osobní výdaje', ''), '|', IFNULL('Skutečnost', '')))) AS INT64) AS druh_key,
    CAST(NULL AS INT64) AS idkontr,
    CAST(NULL AS INT64) AS idzdroje,
    idzam,
    CAST(NULL AS STRING) AS realizovano,
    CAST (idrefpol AS INT64) AS idrefpol
  FROM bronze_firmax.t_vydaje_osobni_skutecnost
  UNION ALL
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    CAST(NULL AS INT64) AS idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Kontrakt', ''), '|', IFNULL('Plán', '')))) AS INT64) AS druh_key,
    idkontr,
    CAST(NULL AS INT64) AS idzdroje,
    CAST(NULL AS INT64) AS idzam,
    CAST(realizovano AS STRING) AS realizovano,
    CAST (NULL AS INT64) AS idrefpol
  FROM bronze_firmax.t_prijmy_plan
  UNION ALL
  SELECT
    idpol, datum, castka, druh, protistrana, ucet, pozn,
    CAST(NULL AS INT64) AS idpob,
    CAST(ABS(FARM_FINGERPRINT(CONCAT(IFNULL('Kontrakt', ''), '|', IFNULL('Skutečnost', '')))) AS INT64) AS druh_key,
    idkontr,
    CAST(NULL AS INT64) AS idzdroje,
    CAST(NULL AS INT64) AS idzam,
    CAST(NULL AS STRING) AS realizovano,
    CAST (idrefpol AS INT64) AS idrefpol
  FROM bronze_firmax.t_prijmy_skutecnost
),

zakaznik_kontraktu AS (
  SELECT
    t.idkontr,
    z.zakaznik_key
  FROM bronze_firmax.t_kontrakty t
  JOIN silver_firmax.D_zakaznik z
    ON z.idzak = t.idzak
   AND DATE(t.datumod) BETWEEN z.platny_od AND z.platny_do
)
 
SELECT
  p.idpol,
  CAST(p.datum AS DATE) AS datum,
  p.druh_key,
  p.idpob,
  p.idzam,
  k.zakaznik_key,
  p.idzdroje,
  p.idkontr,
  p.idrefpol,
  ABS(p.castka) AS abs_castka_kc
FROM plany_a_skutecnost p
LEFT JOIN zakaznik_kontraktu k
  ON k.idkontr = p.idkontr;
 
ALTER TABLE silver_firmax.F_cashflow
  ALTER COLUMN idpol        SET OPTIONS (description = 'Primární klíč – číslo účetního dokladu.'),
  ALTER COLUMN datum        SET OPTIONS (description = 'Datum realizace transakce.'),
  ALTER COLUMN druh_key     SET OPTIONS (description = 'Cizí klíč na D_druh_operace (druh operace + plán/skutečnost).'),
  ALTER COLUMN idpob        SET OPTIONS (description = 'Cizí klíč na D_pobocka – jen nájem a režie.'),
  ALTER COLUMN idzam        SET OPTIONS (description = 'Cizí klíč na D_zamestnanec – jen mzdy a osobní výdaje.'),
  ALTER COLUMN zakaznik_key SET OPTIONS (description = 'Cizí klíč na D_zakaznik – zákazník kontraktu (z t_kontrakty, verze platná k začátku kontraktu); jen příjmy a výdaje na zdroje.'),
  ALTER COLUMN idzdroje     SET OPTIONS (description = 'Cizí klíč na D_zdroj – jen výdaje na zdroje.'),
  ALTER COLUMN idkontr      SET OPTIONS (description = 'Číslo kontraktu (degenerovaná dimenze, bez vazby na F_kontrakt) – jen příjmy a výdaje na zdroje.'),
  ALTER COLUMN idrefpol     SET OPTIONS (description = 'U skutečnosti idpol plánovaného dokladu, který byl realizován.'),
  ALTER COLUMN abs_castka_kc    SET OPTIONS (description = 'Absolutní hodnota částky v Kč (vždy kladná). Příjem = idoper 6, ostatní výdaj.');

ALTER TABLE silver_firmax.D_datum               ADD PRIMARY KEY (datum)            NOT ENFORCED;
ALTER TABLE silver_firmax.D_druh_operace        ADD PRIMARY KEY (druh_key)         NOT ENFORCED;
ALTER TABLE silver_firmax.D_stav_uhrady         ADD PRIMARY KEY (stav_uhrady_key)  NOT ENFORCED;
ALTER TABLE silver_firmax.D_kategorie_zakaznika ADD PRIMARY KEY (idkat)            NOT ENFORCED;
ALTER TABLE silver_firmax.D_typ_zdroje          ADD PRIMARY KEY (idtypzdroje)      NOT ENFORCED;
ALTER TABLE silver_firmax.D_funkce              ADD PRIMARY KEY (idfce)            NOT ENFORCED;
ALTER TABLE silver_firmax.D_zdroj               ADD PRIMARY KEY (idzdroje)         NOT ENFORCED;
ALTER TABLE silver_firmax.D_geo_pobocka         ADD PRIMARY KEY (geo_pobocka_key)  NOT ENFORCED;
ALTER TABLE silver_firmax.D_pobocka             ADD PRIMARY KEY (idpob)            NOT ENFORCED;
ALTER TABLE silver_firmax.D_zamestnanec         ADD PRIMARY KEY (idzam)  NOT ENFORCED;
ALTER TABLE silver_firmax.D_geo_zakaznik        ADD PRIMARY KEY (geo_zakaznik_key) NOT ENFORCED;
ALTER TABLE silver_firmax.D_zakaznik            ADD PRIMARY KEY (zakaznik_key)     NOT ENFORCED;
ALTER TABLE silver_firmax.F_kontrakt            ADD PRIMARY KEY (idkontr)          NOT ENFORCED;
ALTER TABLE silver_firmax.F_cashflow            ADD PRIMARY KEY (idpol)            NOT ENFORCED;
ALTER TABLE silver_firmax.D_kyc_zakaznik        ADD PRIMARY KEY (idzak)            NOT ENFORCED;


ALTER TABLE silver_firmax.D_zdroj
  ADD CONSTRAINT fk_zdroj_typ FOREIGN KEY (idtypzdroje) REFERENCES silver_firmax.D_typ_zdroje(idtypzdroje) NOT ENFORCED;
ALTER TABLE silver_firmax.D_pobocka
  ADD CONSTRAINT fk_pobocka_geo FOREIGN KEY (geo_pobocka_key) REFERENCES silver_firmax.D_geo_pobocka(geo_pobocka_key) NOT ENFORCED;
ALTER TABLE silver_firmax.D_zamestnanec
  ADD CONSTRAINT fk_zamestnanec_funkce  FOREIGN KEY (idfce) REFERENCES silver_firmax.D_funkce(idfce)   NOT ENFORCED,
  ADD CONSTRAINT fk_zamestnanec_pobocka FOREIGN KEY (idpob) REFERENCES silver_firmax.D_pobocka(idpob) NOT ENFORCED;
ALTER TABLE silver_firmax.D_zakaznik
  ADD CONSTRAINT fk_zakaznik_geo       FOREIGN KEY (geo_zakaznik_key) REFERENCES silver_firmax.D_geo_zakaznik(geo_zakaznik_key) NOT ENFORCED,
  ADD CONSTRAINT fk_zakaznik_kat       FOREIGN KEY (idkat)            REFERENCES silver_firmax.D_kategorie_zakaznika(idkat)     NOT ENFORCED,
  ADD CONSTRAINT fk_zakaznik_obchodnik FOREIGN KEY (obchodnik_key)    REFERENCES silver_firmax.D_zamestnanec(idzam)   NOT ENFORCED,
  ADD CONSTRAINT fk_zakaznik_kyc       FOREIGN KEY (idzak)            REFERENCES silver_firmax.D_kyc_zakaznik(idzak)            NOT ENFORCED;


ALTER TABLE silver_firmax.F_kontrakt
  ADD CONSTRAINT fk_kon_zakaznik    FOREIGN KEY (zakaznik_key)     REFERENCES silver_firmax.D_zakaznik(zakaznik_key)       NOT ENFORCED,
  ADD CONSTRAINT fk_kon_pobocka     FOREIGN KEY (idpob)            REFERENCES silver_firmax.D_pobocka(idpob)               NOT ENFORCED,
  ADD CONSTRAINT fk_kon_zamestnanec FOREIGN KEY (idzam)  REFERENCES silver_firmax.D_zamestnanec(idzam) NOT ENFORCED,
  ADD CONSTRAINT fk_kon_zdroj       FOREIGN KEY (idzdroje)         REFERENCES silver_firmax.D_zdroj(idzdroje)              NOT ENFORCED,
  ADD CONSTRAINT fk_kon_stav        FOREIGN KEY (stav_uhrady_key)  REFERENCES silver_firmax.D_stav_uhrady(stav_uhrady_key) NOT ENFORCED,
  ADD CONSTRAINT fk_kon_datum_od    FOREIGN KEY (datum_od)         REFERENCES silver_firmax.D_datum(datum)                 NOT ENFORCED;
  /*ADD CONSTRAINT fk_kon_datum_do    FOREIGN KEY (datum_do)         REFERENCES silver_firmax.D_datum(datum)                 NOT ENFORCED,
  ADD CONSTRAINT fk_kon_vystaveni   FOREIGN KEY (datum_vystaveni)  REFERENCES silver_firmax.D_datum(datum)                 NOT ENFORCED,
  ADD CONSTRAINT fk_kon_splatnost   FOREIGN KEY (datum_splatnosti) REFERENCES silver_firmax.D_datum(datum)                 NOT ENFORCED,
  ADD CONSTRAINT fk_kon_zaplaceni   FOREIGN KEY (datum_zaplaceni)  REFERENCES silver_firmax.D_datum(datum)                 NOT ENFORCED,
  ADD CONSTRAINT fk_kon_hodnoceni   FOREIGN KEY (datum_hodnoceni)  REFERENCES silver_firmax.D_datum(datum)                 NOT ENFORCED; */
ALTER TABLE silver_firmax.F_cashflow
  ADD CONSTRAINT fk_cf_datum       FOREIGN KEY (datum)           REFERENCES silver_firmax.D_datum(datum)                 NOT ENFORCED,
  ADD CONSTRAINT fk_cf_druh        FOREIGN KEY (druh_key)        REFERENCES silver_firmax.D_druh_operace(druh_key)       NOT ENFORCED,
  ADD CONSTRAINT fk_cf_pobocka     FOREIGN KEY (idpob)           REFERENCES silver_firmax.D_pobocka(idpob)               NOT ENFORCED,
  ADD CONSTRAINT fk_cf_zamestnanec FOREIGN KEY (idzam) REFERENCES silver_firmax.D_zamestnanec(idzam) NOT ENFORCED,
  ADD CONSTRAINT fk_cf_zakaznik    FOREIGN KEY (zakaznik_key)    REFERENCES silver_firmax.D_zakaznik(zakaznik_key)       NOT ENFORCED,
  ADD CONSTRAINT fk_cf_zdroj       FOREIGN KEY (idzdroje)        REFERENCES silver_firmax.D_zdroj(idzdroje)              NOT ENFORCED;