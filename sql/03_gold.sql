-- FIRMA X – GOLD VRSTVA
-- Star schéma

CREATE SCHEMA IF NOT EXISTS `your-gcp-project.gold_firmax`
OPTIONS (location = 'EU');

ALTER SCHEMA `your-gcp-project.gold_firmax` SET OPTIONS (
  friendly_name = 'Gold – reportingová vrstva',
  description   = 'Gold vrstva datového skladu Firmy X: denormalizované star schéma (dimenze D_, fakta F_) připravené pro Power BI. Zdroj: silver_firmax.',
  labels        = [('vrstva', 'gold'), ('projekt', 'firmax')]
);

-- D_datum = D_datum + pomocné sloupce pro grafy -------------------------
CREATE OR REPLACE TABLE gold_firmax.D_datum
OPTIONS (
  friendly_name = 'Kalendář',
  description   = 'Časová dimenze po dnech. Hierarchie Rok → Kvartál → Měsíc → Den. Používá se ve více rolích (datum dokladu, kontraktu, vystavení, splatnosti, úhrady, hodnocení).'
)
AS
SELECT
  datum,
  FORMAT_DATE('%Y-%m', datum) BETWEEN '2024-04' AND '2025-01' AS je_vypadek_dat
FROM silver_firmax.D_datum;

ALTER TABLE gold_firmax.D_datum
  ALTER COLUMN datum       SET OPTIONS (description = 'Kalendářní den – primární klíč.'),
  ALTER COLUMN je_vypadek_dat SET OPTIONS (description = 'TRUE = měsíc s neúplnou skutečností (výpadek faktur, úhrad a skutečných příjmů/výdajů 4/2024–1/2025). Vyřazeno z reportu.');


-- D_druh_operace = D_druh_operace + směr toku -------------------------
CREATE OR REPLACE TABLE gold_firmax.D_druh_operace
OPTIONS (
  friendly_name = 'Druh peněžní operace',
  description   = 'Druh operace (Nájem, Zdroje, Mzdy, Osobní výdaje, Režie, Kontrakt) × scénář (Plán / Skutečnost) a směr toku (Příjem / Výdaj). 12 řádků. Hierarchie Tok → Druh operace.'
)
AS
SELECT
  druh_key,
  idoper,
  IF(idoper = 6, 'Příjem', 'Výdaj') AS tok,
  idskut,
  skut                               AS scenar
FROM silver_firmax.D_druh_operace;

ALTER TABLE gold_firmax.D_druh_operace
  ALTER COLUMN druh_key     SET OPTIONS (description = 'Primární klíč (druh operace × scénář).'),
  ALTER COLUMN idoper       SET OPTIONS (description = 'Kód druhu operace: 1 Nájem, 2 Zdroje, 3 Mzdy, 4 Osobní výdaje, 5 Režie, 6 Kontrakt (příjem).'),
  ALTER COLUMN tok          SET OPTIONS (description = 'Směr toku: Příjem / Výdaj.'),
  ALTER COLUMN idskut       SET OPTIONS (description = 'Kód scénáře: 1 Skutečnost, 2 Plán.'),
  ALTER COLUMN scenar       SET OPTIONS (description = 'Scénář: Plán / Skutečnost.');


-- D_stav_uhrady -------------------------------------------------------
CREATE OR REPLACE TABLE gold_firmax.D_stav_uhrady
OPTIONS (
  friendly_name = 'Stav úhrady faktury',
  description   = 'Junk dimenze: zaplaceno (Ano / Ne / Není relevantní) × zaplaceno včas. Klíč stav_uhrady_key = idzaplaceno * 10 + idvcas.'
)
AS
SELECT
  stav_uhrady_key,
  idvcas,
  zaplaceno,
  zaplaceno_vcas
FROM silver_firmax.D_stav_uhrady;

ALTER TABLE gold_firmax.D_stav_uhrady
  ALTER COLUMN stav_uhrady_key SET OPTIONS (description = 'Primární klíč = idzaplaceno * 10 + idvcas.'),
  ALTER COLUMN idvcas          SET OPTIONS (description = 'Kód úhrady včas: 0 Není relevantní, 1 Ano, 2 Ne.'),
  ALTER COLUMN zaplaceno       SET OPTIONS (description = 'Zda je faktura zaplacená.'),
  ALTER COLUMN zaplaceno_vcas  SET OPTIONS (description = 'Zda byla faktura zaplacena do splatnosti.');


-- D_pobocka = D_pobocka + D_geo_pobocka -------------------------------
CREATE OR REPLACE TABLE gold_firmax.D_pobocka
OPTIONS (
  friendly_name = 'Pobočka',
  description   = 'Zploštělá dimenze poboček (centrála + 5 poboček) včetně adresy, okresu, kraje a výše nájmu. Hierarchie Kraj → Okres → Pobočka.'
)
AS
SELECT
  p.idpob,
  p.zkratka,
  p.nazev        AS pobocka,
FROM silver_firmax.D_pobocka p
LEFT JOIN silver_firmax.D_geo_pobocka g ON g.geo_pobocka_key = p.geo_pobocka_key;

ALTER TABLE gold_firmax.D_pobocka
  ALTER COLUMN idpob    SET OPTIONS (description = 'Primární klíč pobočky.'),
  ALTER COLUMN zkratka  SET OPTIONS (description = 'Zkrácený název pobočky.'),
  ALTER COLUMN pobocka  SET OPTIONS (description = 'Celý název pobočky.');

-- D_zdroj = D_zdroj + D_typ_zdroje ------------------------------------
CREATE OR REPLACE TABLE gold_firmax.D_zdroj
OPTIONS (
  friendly_name = 'Zdroj',
  description   = 'Zploštělá dimenze pronajímaných zdrojů (stroje, auta, pracovní čety) včetně typu zdroje, ceníkových nákladů a ceny. Hierarchie Typ zdroje → Zdroj.'
)
AS
SELECT
  z.idzdroje,
  t.typ         AS typ_zdroje
FROM silver_firmax.D_zdroj z
LEFT JOIN silver_firmax.D_typ_zdroje t ON t.idtypzdroje = z.idtypzdroje;

ALTER TABLE gold_firmax.D_zdroj
  ALTER COLUMN idzdroje   SET OPTIONS (description = 'Primární klíč zdroje.'),
  ALTER COLUMN typ_zdroje SET OPTIONS (description = 'Typ zdroje (stroj, auto, pracovní četa).');

-- D_zamestnanec = D_zamestnanec + D_funkce + D_pobocka + nadřízený ----
CREATE OR REPLACE TABLE gold_firmax.D_zamestnanec
OPTIONS (
  friendly_name = 'Zaměstnanec',
  description   = 'Zploštělá dimenze zaměstnanců (SCD1). Obsahuje funkci a její ohodnocení, základní mzdu (plat + ohodnocení), pobočku a nadřízeného. Hierarchie Pobočka → Funkce → Zaměstnanec.'
)
AS
SELECT
  e.idzam,
  e.prijmeni,
  e.jmeno,
  f.nazev                                  AS funkce
FROM silver_firmax.D_zamestnanec e
LEFT JOIN silver_firmax.D_funkce      f ON f.idfce = e.idfce
LEFT JOIN silver_firmax.D_pobocka     p ON p.idpob = e.idpob
LEFT JOIN silver_firmax.D_zamestnanec n ON n.idzam = e.nadrizeny_idzam;

ALTER TABLE gold_firmax.D_zamestnanec
  ALTER COLUMN idzam  SET OPTIONS (description = 'Primární klíč zaměstnance (= idzam).'),
  ALTER COLUMN prijmeni         SET OPTIONS (description = 'Příjmení.'),
  ALTER COLUMN jmeno            SET OPTIONS (description = 'Jméno.'),
  ALTER COLUMN funkce           SET OPTIONS (description = 'Pracovní funkce.');

-- D_zakaznik = D_zakaznik + D_geo_zakaznik + D_kategorie_zakaznika + obchodník a jeho pobočka
-- 1 řádek = 1 verze zákazníka (SCD2 ze silver zůstává, fakta mají zakaznik_key)
CREATE OR REPLACE TABLE gold_firmax.D_zakaznik
OPTIONS (
  friendly_name = 'Zákazník',
  description   = 'Zploštělá dimenze zákazníků (SCD2 – 1 řádek = 1 verze zákazníka). Obsahuje cenovou kategorii a slevu, adresu s okresem a krajem a odpovědného obchodníka včetně jeho pobočky. Pro počet zákazníků použijte DISTINCTCOUNT(idzak).'
)
AS
SELECT
  z.zakaznik_key,
  z.idzak,
  z.nazev,
  z.kredit                           AS kredit_kc,
  k.nazev                            AS kategorie,
  ROUND(k.sleva * 100, 2)            AS sleva_pct,
  CONCAT(e.prijmeni, ' ', e.jmeno)   AS obchodnik,
  p.nazev                            AS obchodnik_pobocka,
  kyc.kyc_stav,
  z.platny_do,
  z.aktualni
FROM silver_firmax.D_zakaznik z
LEFT JOIN silver_firmax.D_kategorie_zakaznika k ON k.idkat = z.idkat
LEFT JOIN silver_firmax.D_geo_zakaznik        g ON g.geo_zakaznik_key = z.geo_zakaznik_key
LEFT JOIN silver_firmax.D_zamestnanec         e ON e.idzam = z.obchodnik_key
LEFT JOIN silver_firmax.D_pobocka             p ON p.idpob = e.idpob
LEFT JOIN silver_firmax.D_kyc_zakaznik       kyc ON kyc.idzak = z.idzak;

ALTER TABLE gold_firmax.D_zakaznik
  ALTER COLUMN zakaznik_key      SET OPTIONS (description = 'Primární klíč verze zákazníka.'),
  ALTER COLUMN idzak             SET OPTIONS (description = 'Business klíč zákazníka (stejný pro všechny verze).'),
  ALTER COLUMN nazev             SET OPTIONS (description = 'Název zákazníka.'),
  ALTER COLUMN kredit_kc         SET OPTIONS (description = 'Kreditní limit zákazníka v Kč.'),
  ALTER COLUMN kategorie         SET OPTIONS (description = 'Cenová kategorie: Normal, Malozákazník, Velkozákazník, VIP.'),
  ALTER COLUMN sleva_pct         SET OPTIONS (description = 'Sleva z ceníku podle cenové kategorie v %.'),
  ALTER COLUMN obchodnik         SET OPTIONS (description = 'Jméno odpovědného obchodníka.'),
  ALTER COLUMN obchodnik_pobocka SET OPTIONS (description = 'Název pobočky obchodníka.'),
  ALTER COLUMN platny_do         SET OPTIONS (description = 'Konec platnosti verze (9999-12-31 = platí dosud).'),
  ALTER COLUMN aktualni          SET OPTIONS (description = 'TRUE = aktuální verze; zákazník je v posledním snímku 31. 8. 2026.'),
  ALTER COLUMN kyc_stav          SET OPTIONS (description = 'Výsledek KYC prověrky: Shoda se sankčním seznamem / Potenciálně rizikový / Bez rizika.');

-- F_kontrakt = silver F_kontrakt + odvozené ukazatele -------------------
CREATE OR REPLACE TABLE gold_firmax.F_kontrakt
OPTIONS (
  friendly_name = 'Kontrakty',
  description   = '1 řádek = 1 kontrakt (faktura 0..1, hodnocení 0..1). Sjednaná cena, fakturovaná částka, rozdíl, splatnost, úhrada, zpoždění a hodnocení spokojenosti (NPS 1–10). Obchodník a jeho pobočka jsou doplněny přes zákazníka.'
)
AS
SELECT
  f.idkontr,
  f.idfaktury,
  f.zakaznik_key,
  f.idpob,
  f.idzam,
  f.idzdroje,
  f.stav_uhrady_key,
  f.datum_od,
  f.datum_vystaveni,
  f.datum_zaplaceni,
  f.datum_hodnoceni,
  f.cena_kontraktu_kc,
  f.fakturovano_kc,
  f.dny_zpozdeni,
  f.nps                                                           AS nps_odpoved_1_10,
  CASE
    WHEN f.nps >= 9 THEN 'Promotér'
    WHEN f.nps >= 7 THEN 'Pasivní'
    WHEN f.nps >= 1 THEN 'Kritik'
  END                                                             AS nps_skupina
FROM silver_firmax.F_kontrakt f;

ALTER TABLE gold_firmax.F_kontrakt
  ALTER COLUMN idkontr                    SET OPTIONS (description = 'Primární klíč – číslo kontraktu.'),
  ALTER COLUMN idfaktury                  SET OPTIONS (description = 'Číslo faktury; NULL = zatím nefakturováno.'),
  ALTER COLUMN zakaznik_key               SET OPTIONS (description = 'Cizí klíč na D_zakaznik – verze zákazníka platná k začátku kontraktu.'),
  ALTER COLUMN idpob                      SET OPTIONS (description = 'Cizí klíč na D_pobocka – pobočka obchodníka zákazníka.'),
  ALTER COLUMN idzam            SET OPTIONS (description = 'Cizí klíč na D_zamestnanec – obchodník odpovědný za zákazníka.'),
  ALTER COLUMN idzdroje                   SET OPTIONS (description = 'Cizí klíč na D_zdroj.'),
  ALTER COLUMN stav_uhrady_key            SET OPTIONS (description = 'Cizí klíč na D_stav_uhrady; NULL = bez faktury.'),
  ALTER COLUMN datum_od                   SET OPTIONS (description = 'Začátek pronájmu.'),
  ALTER COLUMN datum_vystaveni            SET OPTIONS (description = 'Datum vystavení faktury.'),
  ALTER COLUMN datum_zaplaceni            SET OPTIONS (description = 'Datum úhrady faktury.'),
  ALTER COLUMN datum_hodnoceni            SET OPTIONS (description = 'Datum hodnocení spokojenosti.'),
  ALTER COLUMN cena_kontraktu_kc          SET OPTIONS (description = 'Sjednaná cena kontraktu v Kč.'),
  ALTER COLUMN fakturovano_kc             SET OPTIONS (description = 'Fakturovaná částka v Kč.'),
  ALTER COLUMN dny_zpozdeni               SET OPTIONS (description = 'Počet dní po splatnosti (u nezaplacených k dnešku); NULL = zaplaceno včas, není relevantní nebo bez faktury.'),
  ALTER COLUMN nps_odpoved_1_10           SET OPTIONS (description = 'Hodnocení spokojenosti 1–10; NULL = nehodnoceno.'),
  ALTER COLUMN nps_skupina                SET OPTIONS (description = 'Skupina NPS: Kritik (1–6), Pasivní (7–8), Promotér (9–10).');


-- F_cashflow = silver F_cashflow + částka se znaménkem + doplněná pobočka a zákazník
CREATE OR REPLACE TABLE gold_firmax.F_cashflow
OPTIONS (
  friendly_name = 'Peněžní toky',
  description   = '1 řádek = 1 účetní doklad (plán i skutečnost, všechny druhy příjmů a výdajů včetně mezd). castka_kc je vždy kladná, castka_se_znamenkem_kc má + pro příjem a − pro výdaj (pro čisté cash flow stačí SUM). Pobočka je doplněna přes zaměstnance nebo obchodníka zákazníka.'
)
AS
SELECT
  c.idpol,
  c.datum,
  c.druh_key,
  c.zakaznik_key,
  COALESCE(c.idpob, e.idpob, o.idpob)            AS idpob,
  c.idzam,
  c.idzdroje,
  ROUND(c.abs_castka_kc, 2)                          AS abs_castka_kc,
  ROUND(IF(d.idoper = 6, c.abs_castka_kc, -c.abs_castka_kc), 2) AS castka_kc
FROM silver_firmax.F_cashflow c
LEFT JOIN silver_firmax.D_druh_operace d ON d.druh_key = c.druh_key
LEFT JOIN silver_firmax.D_zamestnanec  e ON e.idzam = c.idzam
LEFT JOIN silver_firmax.D_zakaznik     z ON z.zakaznik_key = c.zakaznik_key
LEFT JOIN silver_firmax.D_zamestnanec  o ON o.idzam = z.obchodnik_key
;
 
ALTER TABLE gold_firmax.F_cashflow
  ALTER COLUMN idpol                  SET OPTIONS (description = 'Primární klíč – číslo dokladu.'),
  ALTER COLUMN datum                  SET OPTIONS (description = 'Datum transakce; cizí klíč na D_datum.'),
  ALTER COLUMN druh_key               SET OPTIONS (description = 'Cizí klíč na D_druh_operace.'),
  ALTER COLUMN zakaznik_key           SET OPTIONS (description = 'Cizí klíč na D_zakaznik – jen příjmy a výdaje na zdroje (zákazník kontraktu).'),
  ALTER COLUMN idpob                  SET OPTIONS (description = 'Cizí klíč na D_pobocka – přímo (nájem, režie), přes zaměstnance (mzdy, osobní výdaje) nebo přes obchodníka zákazníka (příjmy, výdaje na zdroje).'),
  ALTER COLUMN idzam                  SET OPTIONS (description = 'Cizí klíč na D_zamestnanec – jen mzdy a osobní výdaje.'),
  ALTER COLUMN idzdroje               SET OPTIONS (description = 'Cizí klíč na D_zdroj – jen výdaje na zdroje.'),
  ALTER COLUMN abs_castka_kc              SET OPTIONS (description = 'Absolutní částka v Kč (vždy kladná).'),
  ALTER COLUMN castka_kc SET OPTIONS (description = 'Částka se znaménkem: + příjem, − výdaj. SUM = čisté cash flow.');


ALTER TABLE gold_firmax.D_datum         ADD PRIMARY KEY (datum)           NOT ENFORCED;
ALTER TABLE gold_firmax.D_druh_operace  ADD PRIMARY KEY (druh_key)        NOT ENFORCED;
ALTER TABLE gold_firmax.D_stav_uhrady   ADD PRIMARY KEY (stav_uhrady_key) NOT ENFORCED;
ALTER TABLE gold_firmax.D_pobocka       ADD PRIMARY KEY (idpob)           NOT ENFORCED;
ALTER TABLE gold_firmax.D_zdroj         ADD PRIMARY KEY (idzdroje)        NOT ENFORCED;
ALTER TABLE gold_firmax.D_zamestnanec   ADD PRIMARY KEY (idzam) NOT ENFORCED;
ALTER TABLE gold_firmax.D_zakaznik      ADD PRIMARY KEY (zakaznik_key)    NOT ENFORCED;
ALTER TABLE gold_firmax.F_kontrakt       ADD PRIMARY KEY (idkontr)         NOT ENFORCED;
ALTER TABLE gold_firmax.F_cashflow      ADD PRIMARY KEY (idpol)           NOT ENFORCED;

ALTER TABLE gold_firmax.F_kontrakt
  ADD CONSTRAINT fk_kon_zakaznik    FOREIGN KEY (zakaznik_key)     REFERENCES gold_firmax.D_zakaznik(zakaznik_key)       NOT ENFORCED,
  ADD CONSTRAINT fk_kon_pobocka     FOREIGN KEY (idpob)            REFERENCES gold_firmax.D_pobocka(idpob)               NOT ENFORCED,
  ADD CONSTRAINT fk_kon_zamestnanec FOREIGN KEY (idzam)  REFERENCES gold_firmax.D_zamestnanec(idzam) NOT ENFORCED,
  ADD CONSTRAINT fk_kon_zdroj       FOREIGN KEY (idzdroje)         REFERENCES gold_firmax.D_zdroj(idzdroje)              NOT ENFORCED,
  ADD CONSTRAINT fk_kon_stav        FOREIGN KEY (stav_uhrady_key)  REFERENCES gold_firmax.D_stav_uhrady(stav_uhrady_key) NOT ENFORCED,
  ADD CONSTRAINT fk_kon_datum_od    FOREIGN KEY (datum_od)         REFERENCES gold_firmax.D_datum(datum)                 NOT ENFORCED;

ALTER TABLE gold_firmax.F_cashflow
  ADD CONSTRAINT fk_cf_datum       FOREIGN KEY (datum)           REFERENCES gold_firmax.D_datum(datum)                 NOT ENFORCED,
  ADD CONSTRAINT fk_cf_druh        FOREIGN KEY (druh_key)        REFERENCES gold_firmax.D_druh_operace(druh_key)       NOT ENFORCED,
  ADD CONSTRAINT fk_cf_zakaznik    FOREIGN KEY (zakaznik_key)    REFERENCES gold_firmax.D_zakaznik(zakaznik_key)       NOT ENFORCED,
  ADD CONSTRAINT fk_cf_pobocka     FOREIGN KEY (idpob)           REFERENCES gold_firmax.D_pobocka(idpob)               NOT ENFORCED,
  ADD CONSTRAINT fk_cf_zamestnanec FOREIGN KEY (idzam) REFERENCES gold_firmax.D_zamestnanec(idzam) NOT ENFORCED,
  ADD CONSTRAINT fk_cf_zdroj       FOREIGN KEY (idzdroje)        REFERENCES gold_firmax.D_zdroj(idzdroje)              NOT ENFORCED;