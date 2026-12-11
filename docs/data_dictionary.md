# Datový slovník

Popis všech tabulek a sloupců datového skladu po vrstvách. Vytvořeno v nástroji Dawiso, kam se popisy načetly z metadat v BigQuery (`friendly_name`, `description`).

## Gold – reportingová vrstva (star schéma pro Power BI)

Dataset `gold_firmax`: 9 tabulek, 56 sloupců.

### `D_datum`

Časová dimenze po dnech. Hierarchie Rok → Kvartál → Měsíc → Den. Používá se ve více rolích (datum dokladu, kontraktu, vystavení, splatnosti, úhrady, hodnocení).

| Sloupec | Popis |
|---|---|
| `datum` | Kalendářní den – primární klíč. |
| `je_vypadek_dat` | TRUE = měsíc s neúplnou skutečností (výpadek faktur, úhrad a skutečných příjmů/výdajů 4/2024–1/2025). Vyřazeno z reportu. |

### `D_druh_operace`

Druh operace (Nájem, Zdroje, Mzdy, Osobní výdaje, Režie, Kontrakt) × scénář (Plán / Skutečnost) a směr toku (Příjem / Výdaj). 12 řádků. Hierarchie Tok → Druh operace.

| Sloupec | Popis |
|---|---|
| `druh_key` | Primární klíč (druh operace × scénář). |
| `idoper` | Kód druhu operace: 1 Nájem, 2 Zdroje, 3 Mzdy, 4 Osobní výdaje, 5 Režie, 6 Kontrakt (příjem). |
| `idskut` | Kód scénáře: 1 Skutečnost, 2 Plán. |
| `scenar` | Scénář: Plán / Skutečnost. |
| `tok` | Směr toku: Příjem / Výdaj. |

### `D_pobocka`

Zploštělá dimenze poboček (centrála + 5 poboček) včetně adresy, okresu, kraje a výše nájmu. Hierarchie Kraj → Okres → Pobočka.

| Sloupec | Popis |
|---|---|
| `idpob` | Primární klíč pobočky. |
| `pobocka` | Celý název pobočky. |
| `zkratka` | Zkrácený název pobočky. |

### `D_stav_uhrady`

Junk dimenze: zaplaceno (Ano / Ne / Není relevantní) × zaplaceno včas. Klíč stav_uhrady_key = idzaplaceno * 10 + idvcas.

| Sloupec | Popis |
|---|---|
| `idvcas` | Kód úhrady včas: 0 Není relevantní, 1 Ano, 2 Ne. |
| `stav_uhrady_key` | Primární klíč = idzaplaceno * 10 + idvcas. |
| `zaplaceno` | Zda je faktura zaplacená. |
| `zaplaceno_vcas` | Zda byla faktura zaplacena do splatnosti. |

### `D_zakaznik`

Zploštělá dimenze zákazníků (SCD2 – 1 řádek = 1 verze zákazníka). Obsahuje cenovou kategorii a slevu, adresu s okresem a krajem a odpovědného obchodníka včetně jeho pobočky. Pro počet zákazníků použijte DISTINCTCOUNT(idzak).

| Sloupec | Popis |
|---|---|
| `aktualni` | TRUE = aktuální verze; zákazník je v posledním snímku 31. 8. 2026. |
| `idzak` | Business klíč zákazníka (stejný pro všechny verze). |
| `kategorie` | Cenová kategorie: Normal, Malozákazník, Velkozákazník, VIP. |
| `kredit_kc` | Kreditní limit zákazníka v Kč. |
| `kyc_stav` | Výsledek KYC prověrky: Shoda se sankčním seznamem / Potenciálně rizikový / Bez rizika. |
| `nazev` | Název zákazníka. |
| `obchodnik` | Jméno odpovědného obchodníka. |
| `obchodnik_pobocka` | Název pobočky obchodníka. |
| `platny_do` | Konec platnosti verze (9999-12-31 = platí dosud). |
| `sleva_pct` | Sleva z ceníku podle cenové kategorie v %. |
| `zakaznik_key` | Primární klíč verze zákazníka. |

### `D_zamestnanec`

Zploštělá dimenze zaměstnanců (SCD1). Obsahuje funkci a její ohodnocení, základní mzdu (plat + ohodnocení), pobočku a nadřízeného. Hierarchie Pobočka → Funkce → Zaměstnanec.

| Sloupec | Popis |
|---|---|
| `funkce` | Pracovní funkce. |
| `idzam` | Primární klíč zaměstnance (= idzam). |
| `jmeno` | Jméno. |
| `prijmeni` | Příjmení. |

### `D_zdroj`

Zploštělá dimenze pronajímaných zdrojů (stroje, auta, pracovní čety) včetně typu zdroje, ceníkových nákladů a ceny. Hierarchie Typ zdroje → Zdroj.

| Sloupec | Popis |
|---|---|
| `idzdroje` | Primární klíč zdroje. |
| `typ_zdroje` | Typ zdroje (stroj, auto, pracovní četa). |

### `F_cashflow`

1 řádek = 1 účetní doklad (plán i skutečnost, všechny druhy příjmů a výdajů včetně mezd). castka_kc je vždy kladná, castka_se_znamenkem_kc má + pro příjem a − pro výdaj (pro čisté cash flow stačí SUM). Pobočka je doplněna přes zaměstnance nebo obchodníka zákazníka.

| Sloupec | Popis |
|---|---|
| `abs_castka_kc` | Absolutní částka v Kč (vždy kladná). |
| `castka_kc` | Částka se znaménkem: + příjem, − výdaj. SUM = čisté cash flow. |
| `datum` | Datum transakce; cizí klíč na D_datum. |
| `druh_key` | Cizí klíč na D_druh_operace. |
| `idpob` | Cizí klíč na D_pobocka – přímo (nájem, režie), přes zaměstnance (mzdy, osobní výdaje) nebo přes obchodníka zákazníka (příjmy, výdaje na zdroje). |
| `idpol` | Primární klíč – číslo dokladu. |
| `idzam` | Cizí klíč na D_zamestnanec – jen mzdy a osobní výdaje. |
| `idzdroje` | Cizí klíč na D_zdroj – jen výdaje na zdroje. |
| `zakaznik_key` | Cizí klíč na D_zakaznik – jen příjmy a výdaje na zdroje (zákazník kontraktu). |

### `F_kontrakt`

1 řádek = 1 kontrakt (faktura 0..1, hodnocení 0..1). Sjednaná cena, fakturovaná částka, rozdíl, splatnost, úhrada, zpoždění a hodnocení spokojenosti (NPS 1–10). Obchodník a jeho pobočka jsou doplněny přes zákazníka.

| Sloupec | Popis |
|---|---|
| `cena_kontraktu_kc` | Sjednaná cena kontraktu v Kč. |
| `datum_hodnoceni` | Datum hodnocení spokojenosti. |
| `datum_od` | Začátek pronájmu. |
| `datum_vystaveni` | Datum vystavení faktury. |
| `datum_zaplaceni` | Datum úhrady faktury. |
| `dny_zpozdeni` | Počet dní po splatnosti (u nezaplacených k dnešku); NULL = zaplaceno včas, není relevantní nebo bez faktury. |
| `fakturovano_kc` | Fakturovaná částka v Kč. |
| `idfaktury` | Číslo faktury; NULL = zatím nefakturováno. |
| `idkontr` | Primární klíč – číslo kontraktu. |
| `idpob` | Cizí klíč na D_pobocka – pobočka obchodníka zákazníka. |
| `idzam` | Cizí klíč na D_zamestnanec – obchodník odpovědný za zákazníka. |
| `idzdroje` | Cizí klíč na D_zdroj. |
| `nps_odpoved_1_10` | Hodnocení spokojenosti 1–10; NULL = nehodnoceno. |
| `nps_skupina` | Skupina NPS: Kritik (1–6), Pasivní (7–8), Promotér (9–10). |
| `stav_uhrady_key` | Cizí klíč na D_stav_uhrady; NULL = bez faktury. |
| `zakaznik_key` | Cizí klíč na D_zakaznik – verze zákazníka platná k začátku kontraktu. |

## Silver – očištěná data v dimenzionálním modelu

Dataset `silver_firmax`: 15 tabulek, 99 sloupců.

### `D_datum`

Časová dimenze po dnech. Hierarchie Rok → Kvartál → Měsíc → Den. Generováno v SQL (GENERATE_DATE_ARRAY).

| Sloupec | Popis |
|---|---|
| `datum` | Kalendářní den – primární klíč. |
| `den` | Den v měsíci (1–31). |
| `kvartal` | Kvartál (1–4). |
| `mesic` | Číslo měsíce (1–12). |
| `mesic_nazev` | Název měsíce. |
| `rok` | Kalendářní rok. |

### `D_druh_operace`

Druh peněžní operace × scénář (plán / skutečnost). Zdroj: pomOper, pomSkut + ručně doplněný příjem z kontraktu (idoper 6).

| Sloupec | Popis |
|---|---|
| `druh_key` | Primární klíč – hash kombinace druhu operace a scénáře. |
| `druh_operace` | Název druhu operace. |
| `idoper` | Kód druhu operace: 1 Nájem, 2 Zdroje, 3 Mzdy, 4 Osobní výdaje, 5 Režie, 6 Kontrakt (příjem). |
| `idskut` | Kód scénáře: 1 Skutečnost, 2 Plán. |
| `skut` | Název scénáře: Skutečnost / Plán. |

### `D_funkce`

Pracovní funkce zaměstnanců a jejich ohodnocení. Zdroj: t_funkce.

| Sloupec | Popis |
|---|---|
| `idfce` | Primární klíč funkce. |
| `nazev` | Název pracovní funkce, např. Obchodník, Řidič, Ředitel pobočky. |
| `ohodnoceni_kc` | Měsíční příplatek za výkon funkce v Kč, přičítá se k základnímu platu. |

### `D_geo_pobocka`

Adresy poboček s okresem a krajem (1 řádek = 1 adresa). Zdroj: t_pobocky + t_PSC, t_Okresy, t_Kraje.

| Sloupec | Popis |
|---|---|
| `geo_pobocka_key` | Primární klíč adresy (hash ulice, města a PSČ). |
| `kraj` | Kraj podle okresu. |
| `mesto` | Město. |
| `okres` | Okres podle PSČ. |
| `psc` | Poštovní směrovací číslo. |
| `ulice` | Ulice a číslo popisné. |

### `D_geo_zakaznik`

Adresy zákazníků s okresem a krajem (1 řádek = 1 adresa) ze všech tří tabulek zákazníků. Zdroj: t_zakaznici + snímky + t_PSC, t_Okresy, t_Kraje.

| Sloupec | Popis |
|---|---|
| `geo_zakaznik_key` | Primární klíč adresy (hash ulice, města a PSČ). |
| `kraj` | Kraj podle okresu. |
| `mesto` | Město. |
| `okres` | Okres podle PSČ. |
| `psc` | Poštovní směrovací číslo. |
| `ulice` | Ulice a číslo popisné. |

### `D_kategorie_zakaznika`

Cenová kategorie zákazníka určující slevu z ceníku. Zdroj: t_kategorie_zakazniku.

| Sloupec | Popis |
|---|---|
| `idkat` | Primární klíč kategorie zákazníka. |
| `nazev` | Název kategorie: Normal, Malozákazník, Velkozákazník, VIP. |
| `sleva` | Sleva z ceníkové ceny jako podíl (0.05 = 5 %). |

### `D_kyc_zakaznik`

Výsledek KYC/AML prověrky všech zákazníků proti konsolidovanému sankčnímu seznamu EU (nařízení 269/2014, příloha I). 1 řádek = 1 zákazník. Shoda = shoda celých slov názvu zákazníka se jménem nebo aliasem ze seznamu. Potenciálně rizikový = bez IČO nebo se zahraniční adresou. Zdroj: D_zakaznik, D_geo_zakaznik, bronze sanction_list.

| Sloupec | Popis |
|---|---|
| `datum_kontroly` | Datum provedení prověrky. |
| `idzak` | Primární klíč – business klíč zákazníka (idzak). |
| `je_rizikovy` | TRUE = zákazník bez IČO nebo se zahraniční adresou. |
| `kyc_stav` | Výsledek prověrky: Shoda se sankčním seznamem / Potenciálně rizikový / Bez rizika. |
| `sankce_shoda` | Jméno subjektu ze sankčního seznamu EU, se kterým se zákazník shoduje; NULL = bez shody. |

### `D_pobocka`

Centrála a 5 poboček Firmy X. Zdroj: t_pobocky.

| Sloupec | Popis |
|---|---|
| `geo_pobocka_key` | Cizí klíč na D_geo_pobocka – adresa pobočky. |
| `idpob` | Primární klíč pobočky. |
| `najem_kc` | Měsíční nájem pobočky v Kč (0 = vlastní prostory). |
| `nazev` | Celý název pobočky. |
| `zkratka` | Zkrácený název pobočky. |

### `D_stav_uhrady`

Junk dimenze: kombinace „zaplaceno“ × „zaplaceno včas“ (9 řádků). Zdroj: pomZaplaceno, pomVcas.

| Sloupec | Popis |
|---|---|
| `idvcas` | Kód úhrady včas: 0 Není relevantní, 1 Ano, 2 Ne. |
| `idzaplaceno` | Kód zaplacení: 0 Není relevantní, 1 Ano, 2 Ne. |
| `stav_uhrady_key` | Primární klíč = idzaplaceno * 10 + idvcas. |
| `zaplaceno` | Zda je faktura zaplacená. |
| `zaplaceno_vcas` | Zda byla faktura zaplacena do splatnosti. |

### `D_typ_zdroje`

Typ pronajímaného zdroje (stroj, auto, pracovní četa). Nadřazená úroveň D_zdroj. Zdroj: t_typy_zdroju.

| Sloupec | Popis |
|---|---|
| `idtypzdroje` | Primární klíč typu zdroje. |
| `typ` | Název typu zdroje, např. Speciální stroj, Nákladní auto, Pracovní četa – zedníci. |

### `D_zakaznik`

Zákazníci Firmy X (SCD2 ze snímků: původní stav, 31. 12. 2025, 31. 8. 2026). Zákazník, který z dalšího snímku zmizel, má verzi ukončenou (ukončená spolupráce). Zdroj: t_zakaznici, t_zakaznici_2025-12-31, t_zakaznici_2026-08-31.

| Sloupec | Popis |
|---|---|
| `aktualni` | TRUE = aktuální verze zákazníka (je v posledním snímku). |
| `geo_zakaznik_key` | Cizí klíč na D_geo_zakaznik – adresa zákazníka. |
| `ico` | IČO zákazníka. |
| `idkat` | Cizí klíč na D_kategorie_zakaznika – cenová kategorie. |
| `idzak` | Business klíč zákazníka ze zdrojového systému. |
| `kredit` | Kreditní limit zákazníka v Kč. |
| `nazev` | Název zákazníka. |
| `obchodnik_key` | Cizí klíč na D_zamestnanec – odpovědný obchodník. |
| `platny_do` | Konec platnosti verze (9999-12-31 = platí dosud). |
| `platny_od` | Začátek platnosti verze (1900-01-01 = od počátku). |
| `zakaznik_key` | Primární klíč verze zákazníka (surrogate key). |

### `D_zamestnanec`

Zaměstnanci Firmy X (SCD1 – zdroj obsahuje jen aktuální stav, změny se přepisují). 1 řádek = 1 zaměstnanec. Hierarchie Pobočka → Funkce → Zaměstnanec. Zdroj: t_zamestnanci.

| Sloupec | Popis |
|---|---|
| `idfce` | Cizí klíč na D_funkce. |
| `idpob` | Cizí klíč na D_pobocka. |
| `idzam` | Primární klíč zaměstnance ze zdrojového systému. |
| `jmeno` | Jméno. |
| `nadrizeny_idzam` | idzam nadřízeného zaměstnance. |
| `plat_kc` | Základní měsíční plat v Kč (bez ohodnocení funkce). |
| `prijmeni` | Příjmení. |
| `titul` | Akademický titul. |

### `D_zdroj`

Pronajímané zdroje – stroje, auta a pracovní čety. Hierarchie Typ zdroje → Zdroj. Zdroj: t_zdroje.

| Sloupec | Popis |
|---|---|
| `cena_kc` | Ceníková cena pronájmu zákazníkovi za jedno období v Kč (před slevou). |
| `idtypzdroje` | Cizí klíč na D_typ_zdroje. |
| `idzdroje` | Primární klíč zdroje. |
| `naklady_kc` | Ceníkové náklady Firmy X na zdroj za jedno období pronájmu v Kč. |
| `nazev` | Název zdroje, např. bagr Béďa 2. |
| `popis` | Doplňující popis zdroje (model, určení). |
| `zkratka` | Krátký interní kód zdroje. |

### `F_cashflow`

1 řádek = 1 účetní doklad. UNION 6 tabulek plánu (kniha závazků a pohledávek) a 6 tabulek skutečnosti (peněžní deník) včetně mezd. Zákazník kontraktu je doplněn ze zdrojové tabulky t_kontrakty.

| Sloupec | Popis |
|---|---|
| `abs_castka_kc` | Absolutní hodnota částky v Kč (vždy kladná). Příjem = idoper 6, ostatní výdaj. |
| `datum` | Datum realizace transakce. |
| `druh_key` | Cizí klíč na D_druh_operace (druh operace + plán/skutečnost). |
| `idkontr` | Číslo kontraktu (degenerovaná dimenze, bez vazby na F_kontrakt) – jen příjmy a výdaje na zdroje. |
| `idpob` | Cizí klíč na D_pobocka – jen nájem a režie. |
| `idpol` | Primární klíč – číslo účetního dokladu. |
| `idrefpol` | U skutečnosti idpol plánovaného dokladu, který byl realizován. |
| `idzam` | Cizí klíč na D_zamestnanec – jen mzdy a osobní výdaje. |
| `idzdroje` | Cizí klíč na D_zdroj – jen výdaje na zdroje. |
| `zakaznik_key` | Cizí klíč na D_zakaznik – zákazník kontraktu (z t_kontrakty, verze platná k začátku kontraktu); jen příjmy a výdaje na zdroje. |

### `F_kontrakt`

1 řádek = 1 kontrakt (faktura 0..1, hodnocení 0..1). Zdroj: t_kontrakty, t_faktury_vydane, t_spokojenost. Prohozené sloupce data vystavení a splatnosti jsou opraveny.

| Sloupec | Popis |
|---|---|
| `cena_kontraktu_kc` | Cena sjednaná v kontraktu v Kč. |
| `datum_do` | Konec pronájmu. |
| `datum_hodnoceni` | Datum hodnocení spokojenosti. |
| `datum_od` | Začátek pronájmu. |
| `datum_splatnosti` | Datum splatnosti faktury (ve zdroji sloupec dat_vystaveni – prohozené). |
| `datum_vystaveni` | Datum vystavení faktury (ve zdroji sloupec dat_splatnosti – prohozené). |
| `datum_zaplaceni` | Datum skutečné úhrady faktury. |
| `dny_zpozdeni` | Počet dní po splatnosti (u nezaplacených k dnešku); NULL = zaplaceno včas, není relevantní nebo bez faktury. |
| `fakturovano_kc` | Fakturovaná částka v Kč. |
| `idfaktury` | Číslo faktury; NULL = kontrakt zatím nefakturován. |
| `idkontr` | Primární klíč – číslo kontraktu. |
| `idpob` | Cizí klíč na D_pobocka – pobočka obchodníka zákazníka (odvozeno). |
| `idzam` | Cizí klíč na D_zamestnanec – obchodník zákazníka (odvozeno). |
| `idzdroje` | Cizí klíč na D_zdroj – pronajatý zdroj. |
| `nps` | Hodnocení spokojenosti zákazníkem na škále 1–10. |
| `stav_uhrady_key` | Cizí klíč na D_stav_uhrady; NULL = bez faktury. |
| `zakaznik_key` | Cizí klíč na D_zakaznik – verze zákazníka platná k začátku kontraktu. |

## Bronze – surová data z CSV

Dataset `bronze_firmax`: 37 tabulek, 254 sloupců.

<details><summary><code>pomDen</code> – sloupců: 1</summary>

Pomocný číselník dnů (surová data z CSV).

| Sloupec | Popis |
|---|---|
| `string_field_0` | Den (surová hodnota z CSV bez hlavičky – název sloupce vygeneroval BigQuery). |

</details>

<details><summary><code>pomMesic</code> – sloupců: 5</summary>

Pomocný číselník měsíců s počátkem a koncem měsíce (surová data z CSV).

| Sloupec | Popis |
|---|---|
| `mesic` | Číslo měsíce 1–12. |
| `mesic_konec` | Poslední den měsíce (text). |
| `mesic_start` | První den měsíce (text). |
| `mesic_text` | Název měsíce. |
| `rok` | Rok. |

</details>

<details><summary><code>pomOper</code> – sloupců: 2</summary>

Číselník druhů výdajových operací: Nájem, Zdroje, Mzdy, Osobní výdaje, Režie.

| Sloupec | Popis |
|---|---|
| `idoper` | Identifikátor druhu operace. |
| `oper` | Název druhu operace (Nájem, Zdroje, Mzdy, Osobní výdaje, Režie). |

</details>

<details><summary><code>pomSkut</code> – sloupců: 2</summary>

Číselník scénáře: Skutečnost / Plán.

| Sloupec | Popis |
|---|---|
| `idskut` | Identifikátor scénáře. |
| `skut` | Scénář: Skutečnost / Plán. |

</details>

<details><summary><code>pomTok</code> – sloupců: 2</summary>

Číselník směru toku: Příjem / Výdaj.

| Sloupec | Popis |
|---|---|
| `idtok` | Identifikátor směru toku. |
| `tok` | Směr toku: Příjem / Výdaj. |

</details>

<details><summary><code>pomVcas</code> – sloupců: 2</summary>

Číselník úhrady faktury včas: Není relevantní / Ano / Ne.

| Sloupec | Popis |
|---|---|
| `idvcas` | Identifikátor stavu úhrady včas. |
| `vcas` | Zaplaceno včas: Není relevantní / Ano / Ne. |

</details>

<details><summary><code>pomZaplaceno</code> – sloupců: 2</summary>

Číselník zaplacení faktury: Není relevantní / Ano / Ne.

| Sloupec | Popis |
|---|---|
| `idzaplaceno` | Identifikátor stavu zaplacení. |
| `zaplaceno` | Zaplaceno: Není relevantní / Ano / Ne. |

</details>

<details><summary><code>sanction_list</code> – sloupců: 16</summary>

Seznam sankcionovaných osob a subjektů. Slouží ke kontrole zákazníků (KYC/AML) – porovnání jmen a identifikátorů zákazníků se sankčním seznamem.

| Sloupec | Popis |
|---|---|
| `addresses` | Adresy. |
| `aliases` | Alternativní jména a přepisy jména. |
| `birth_date` | Datum narození (u osob). |
| `countries` | Země spojené se subjektem (kódy zemí). |
| `dataset` | Zdrojové sankční seznamy, ve kterých se subjekt vyskytuje. |
| `emails` | E-maily. |
| `first_seen` | Kdy se záznam poprvé objevil v seznamu. |
| `id` | Identifikátor záznamu v sankčním seznamu. |
| `identifiers` | Identifikátory (registrační čísla, pasy apod.). |
| `last_change` | Poslední změna záznamu. |
| `last_seen` | Kdy byl záznam naposledy potvrzen v seznamu. |
| `name` | Jméno osoby nebo název subjektu. |
| `phones` | Telefony. |
| `program_ids` | Identifikátory sankčních programů. |
| `sanctions` | Popis uložených sankcí. |
| `schema` | Typ entity (osoba, firma, …). |

</details>

<details><summary><code>t_faktury_vydane</code> – sloupců: 9</summary>

Deník vystavených faktur – částka, data vystavení, splatnosti a úhrady (POZOR: sloupce dat_vystaveni a dat_splatnosti jsou prohozené).

| Sloupec | Popis |
|---|---|
| `cena_celkem` | Fakturovaná částka v Kč. |
| `dat_splatnosti` | POZOR: ve skutečnosti datum vystavení (sloupce jsou ve zdroji prohozené). |
| `dat_vystaveni` | POZOR: ve skutečnosti datum splatnosti (sloupce jsou ve zdroji prohozené). |
| `dat_zaplaceno` | Datum úhrady faktury. |
| `idfaktury` | Číslo faktury (primární klíč). |
| `idkontr` | Kontrakt (FK na t_kontrakty). |
| `idvcas` | Zaplaceno včas (FK na pomVcas). |
| `idzak` | Zákazník (FK na t_zakaznici). |
| `idzaplaceno` | Zaplaceno (FK na pomZaplaceno). |

</details>

<details><summary><code>t_funkce</code> – sloupců: 3</summary>

Pracovní funkce a jejich ohodnocení.

| Sloupec | Popis |
|---|---|
| `idfce` | Identifikátor funkce (primární klíč). |
| `Nazev` | Název funkce. |
| `Ohodnoceni` | Ohodnocení funkce v Kč, přičítá se k platu. |

</details>

<details><summary><code>t_kategorie_zakazniku</code> – sloupců: 3</summary>

Cenové kategorie zákazníků a slevy.

| Sloupec | Popis |
|---|---|
| `idkat` | Identifikátor kategorie (primární klíč). |
| `Nazev` | Název kategorie (Normal / Malozákazník / Velkozákazník / VIP). |
| `Sleva` | Sleva z ceníku pro kategorii. |

</details>

<details><summary><code>t_kontrakty</code> – sloupců: 7</summary>

Kontrakty – pronájem zdroje zákazníkovi na období, sjednaná cena a plánované náklady.

| Sloupec | Popis |
|---|---|
| `cena_celkem` | Sjednaná cena kontraktu v Kč. |
| `datumdo` | Konec pronájmu. |
| `datumod` | Začátek pronájmu. |
| `idkontr` | Číslo kontraktu (primární klíč). |
| `idzak` | Zákazník (FK na t_zakaznici). |
| `idzdroje` | Pronajatý zdroj (FK na t_zdroje). |
| `naklady_celkem` | Plánované náklady kontraktu v Kč. |

</details>

<details><summary><code>t_Kraje</code> – sloupců: 2</summary>

Číselník krajů ČR.

| Sloupec | Popis |
|---|---|
| `idkraj` | Identifikátor kraje (primární klíč). |
| `Kraj` | Název kraje. |

</details>

<details><summary><code>t_Okresy</code> – sloupců: 3</summary>

Číselník okresů ČR s vazbou na kraj.

| Sloupec | Popis |
|---|---|
| `idkraj` | Kraj (FK na t_Kraje). |
| `idokres` | Identifikátor okresu (primární klíč). |
| `Okres` | Název okresu. |

</details>

<details><summary><code>t_pobocky</code> – sloupců: 10</summary>

Centrála a pobočky – adresa, kontakty, nájem.

| Sloupec | Popis |
|---|---|
| `Email` | E-mail. |
| `Fax` | Fax. |
| `idpob` | Identifikátor pobočky (primární klíč). |
| `Mesto` | Město. |
| `Najem` | Nájem pobočky v Kč. |
| `Nazev` | Název pobočky. |
| `PSC` | PSČ (FK na t_PSC). |
| `Telefon` | Telefon. |
| `Ulice` | Ulice a číslo popisné. |
| `Zkratka` | Zkratka pobočky. |

</details>

<details><summary><code>t_prijmy_plan</code> – sloupců: 9</summary>

Kniha pohledávek – plánované příjmy z kontraktů.

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Plánované datum platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idkontr` | Číslo kontraktu (FK na t_kontrakty). |
| `idpol` | Číslo dokladu (primární klíč). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `realizovano` | Příznak, zda byla plánovaná platba realizována. |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_prijmy_skutecnost</code> – sloupců: 9</summary>

Peněžní deník – skutečné příjmy z kontraktů.

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Datum realizace platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idkontr` | Číslo kontraktu (FK na t_kontrakty). |
| `idpol` | Číslo dokladu (primární klíč). |
| `idrefpol` | Odkaz na idpol plánovaného dokladu (vazba skutečnost → plán). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_PSC</code> – sloupců: 2</summary>

Převodník PSČ → okres.

| Sloupec | Popis |
|---|---|
| `idokres` | Okres (FK na t_Okresy). |
| `PSC` | PSČ (primární klíč). |

</details>

<details><summary><code>t_spokojenost</code> – sloupců: 4</summary>

Hodnocení spokojenosti zákazníků s kontraktem (NPS 1–10).

| Sloupec | Popis |
|---|---|
| `datum` | Datum hodnocení. |
| `idkontr` | Hodnocený kontrakt (FK na t_kontrakty). |
| `idzak` | Zákazník (FK na t_zakaznici). |
| `NPS` | Odpověď zákazníka na otázku doporučení, škála 1–10. |

</details>

<details><summary><code>t_typy_zdroju</code> – sloupců: 2</summary>

Typy pronajímaných zdrojů.

| Sloupec | Popis |
|---|---|
| `idtypzdroje` | Identifikátor typu zdroje (primární klíč). |
| `Typ` | Typ zdroje (stroj, auto, pracovní četa). |

</details>

<details><summary><code>t_ukoly</code> – sloupců: 3</summary>

Úkoly zaměstnanců (v modelu nevyužito).

| Sloupec | Popis |
|---|---|
| `idukolu` | Identifikátor úkolu (primární klíč). |
| `idzam` | Zaměstnanec (FK na t_zamestnanci). |
| `popis` | Popis úkolu. |

</details>

<details><summary><code>t_vydaje_mzdy_plan</code> – sloupců: 9</summary>

Kniha závazků – plánované mzdy.

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Plánované datum platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idpol` | Číslo dokladu (primární klíč). |
| `idzam` | Zaměstnanec (FK na t_zamestnanci). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `realizovano` | Příznak, zda byla plánovaná platba realizována. |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_vydaje_mzdy_skutecnost</code> – sloupců: 9</summary>

Peněžní deník – vyplacené mzdy.

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Datum realizace platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idpol` | Číslo dokladu (primární klíč). |
| `idrefpol` | Odkaz na idpol plánovaného dokladu (vazba skutečnost → plán). |
| `idzam` | Zaměstnanec (FK na t_zamestnanci). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_vydaje_najem_plan</code> – sloupců: 9</summary>

Kniha závazků – plánovaný nájem poboček.

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Plánované datum platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idpob` | Pobočka (FK na t_pobocky). |
| `idpol` | Číslo dokladu (primární klíč). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `realizovano` | Příznak, zda byla plánovaná platba realizována. |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_vydaje_najem_skutecnost</code> – sloupců: 9</summary>

Peněžní deník – zaplacený nájem poboček.

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Datum realizace platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idpob` | Pobočka (FK na t_pobocky). |
| `idpol` | Číslo dokladu (primární klíč). |
| `idrefpol` | Odkaz na idpol plánovaného dokladu (vazba skutečnost → plán). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_vydaje_osobni_plan</code> – sloupců: 9</summary>

Kniha závazků – plánované osobní výdaje zaměstnanců.

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Plánované datum platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idpol` | Číslo dokladu (primární klíč). |
| `idzam` | Zaměstnanec (FK na t_zamestnanci). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `realizovano` | Příznak, zda byla plánovaná platba realizována. |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_vydaje_osobni_skutecnost</code> – sloupců: 9</summary>

Peněžní deník – skutečné osobní výdaje zaměstnanců (cestovné, stravné…).

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Datum realizace platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idpol` | Číslo dokladu (primární klíč). |
| `idrefpol` | Odkaz na idpol plánovaného dokladu (vazba skutečnost → plán). |
| `idzam` | Zaměstnanec (FK na t_zamestnanci). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_vydaje_rezie_plan</code> – sloupců: 9</summary>

Kniha závazků – plánovaná režie poboček.

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Plánované datum platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idpob` | Pobočka (FK na t_pobocky). |
| `idpol` | Číslo dokladu (primární klíč). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `realizovano` | Příznak, zda byla plánovaná platba realizována. |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_vydaje_rezie_skutecnost</code> – sloupců: 9</summary>

Peněžní deník – skutečná režie poboček (energie, úklid…).

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Datum realizace platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idpob` | Pobočka (FK na t_pobocky). |
| `idpol` | Číslo dokladu (primární klíč). |
| `idrefpol` | Odkaz na idpol plánovaného dokladu (vazba skutečnost → plán). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_vydaje_zdroje_plan</code> – sloupců: 10</summary>

Kniha závazků – plánované výdaje na zdroje.

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Plánované datum platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idkontr` | Číslo kontraktu (FK na t_kontrakty). |
| `idpol` | Číslo dokladu (primární klíč). |
| `idzdroje` | Pronajímaný zdroj (FK na t_zdroje). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `realizovano` | Příznak, zda byla plánovaná platba realizována. |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_vydaje_zdroje_skutecnost</code> – sloupců: 10</summary>

Peněžní deník – skutečné výdaje na zdroje (údržba, pronájem třetí strany).

| Sloupec | Popis |
|---|---|
| `castka` | Částka dokladu v Kč. |
| `datum` | Datum realizace platby. |
| `druh` | Druh dokladu – textový popis operace ze zdrojového systému. |
| `idkontr` | Číslo kontraktu (FK na t_kontrakty). |
| `idpol` | Číslo dokladu (primární klíč). |
| `idrefpol` | Odkaz na idpol plánovaného dokladu (vazba skutečnost → plán). |
| `idzdroje` | Pronajímaný zdroj (FK na t_zdroje). |
| `pozn` | Poznámka k dokladu. |
| `protistrana` | Protistrana platby (plátce nebo příjemce). |
| `ucet` | Účet, přes který platba prošla. |

</details>

<details><summary><code>t_zakaznici</code> – sloupců: 14</summary>

Zákazníci – původní stav od vzniku Firmy X.

| Sloupec | Popis |
|---|---|
| `Fax` | Fax. |
| `ICO` | IČO zákazníka. |
| `idkat` | Cenová kategorie zákazníka (FK na t_kategorie_zakazniku). |
| `idzak` | Identifikátor zákazníka (primární klíč). |
| `idzam` | Odpovědný obchodník (FK na t_zamestnanci). |
| `Kredit` | Kreditní limit zákazníka v Kč. |
| `Mesto` | Město. |
| `Nazev` | Název zákazníka. |
| `Pozn` | Poznámka. |
| `PSC` | PSČ (FK na t_PSC). |
| `Telefon` | Telefon. |
| `Ulice` | Ulice a číslo popisné. |
| `WWW` | Webová stránka. |
| `Zkratka` | Zkratka názvu zákazníka. |

</details>

<details><summary><code>t_zakaznici_2025-12-31</code> – sloupců: 14</summary>

Snímek zákazníků k 31. 12. 2025.

| Sloupec | Popis |
|---|---|
| `Fax` | Fax. |
| `ICO` | IČO zákazníka. |
| `idkat` | Cenová kategorie zákazníka (FK na t_kategorie_zakazniku). |
| `idzak` | Identifikátor zákazníka (primární klíč). |
| `idzam` | Odpovědný obchodník (FK na t_zamestnanci). |
| `Kredit` | Kreditní limit zákazníka v Kč. |
| `Mesto` | Město. |
| `Nazev` | Název zákazníka. |
| `Pozn` | Poznámka. |
| `PSC` | PSČ (FK na t_PSC). |
| `Telefon` | Telefon. |
| `Ulice` | Ulice a číslo popisné. |
| `WWW` | Webová stránka. |
| `Zkratka` | Zkratka názvu zákazníka. |

</details>

<details><summary><code>t_zakaznici_2026-08-31</code> – sloupců: 14</summary>

Snímek zákazníků k 31. 8. 2026.

| Sloupec | Popis |
|---|---|
| `Fax` | Fax. |
| `ICO` | IČO zákazníka. |
| `idkat` | Cenová kategorie zákazníka (FK na t_kategorie_zakazniku). |
| `idzak` | Identifikátor zákazníka (primární klíč). |
| `idzam` | Odpovědný obchodník (FK na t_zamestnanci). |
| `Kredit` | Kreditní limit zákazníka v Kč. |
| `Mesto` | Město. |
| `Nazev` | Název zákazníka. |
| `Pozn` | Poznámka. |
| `PSC` | PSČ (FK na t_PSC). |
| `Telefon` | Telefon. |
| `Ulice` | Ulice a číslo popisné. |
| `WWW` | Webová stránka. |
| `Zkratka` | Zkratka názvu zákazníka. |

</details>

<details><summary><code>t_zakaznici_kategorie</code> – sloupců: 7</summary>

Kategorie A/B/C zákazníků: stanovená 2022 vs. podle aktuálních tržeb.

| Sloupec | Popis |
|---|---|
| `idzak` | Zákazník (FK na t_zakaznici). |
| `kategorie_dle_aktualnich_trzeb` | Kategorie A/B/C podle tržeb za posledních 12 měsíců. |
| `kategorie_stanovena_2022` | Kategorie A/B/C stanovená v roce 2022. |
| `nazev_zakaznika` | Název zákazníka. |
| `trzby_2022_kc` | Tržby zákazníka v roce 2022 v Kč. |
| `trzby_posledních_12m_kc` | Tržby zákazníka za posledních 12 měsíců v Kč. |
| `zmena_kategorie` | TRUE = kategorie z roku 2022 už neodpovídá aktuálním tržbám. |

</details>

<details><summary><code>t_zamestnanci</code> – sloupců: 8</summary>

Zaměstnanci – plat, nadřízený, pobočka, funkce.

| Sloupec | Popis |
|---|---|
| `idfce` | Funkce (FK na t_funkce). |
| `idpob` | Pobočka (FK na t_pobocky). |
| `idzam` | Identifikátor zaměstnance (primární klíč). |
| `Jmeno` | Jméno. |
| `Nadrizeny` | idzam nadřízeného (FK na t_zamestnanci). |
| `Plat` | Základní plat v Kč. |
| `Prijmeni` | Příjmení. |
| `Titul` | Titul. |

</details>

<details><summary><code>t_zdroje</code> – sloupců: 7</summary>

Pronajímané zdroje – stroje, auta, čety; náklady a ceník.

| Sloupec | Popis |
|---|---|
| `cena` | Ceníková cena pronájmu v Kč. |
| `idtypzdroje` | Typ zdroje (FK na t_typy_zdroju). |
| `idzdroje` | Identifikátor zdroje (primární klíč). |
| `naklady` | Ceníkové náklady zdroje v Kč. |
| `Nazev` | Název zdroje. |
| `Popis` | Popis zdroje. |
| `Zkratka` | Zkratka zdroje. |

</details>
