# Datový sklad a manažerský report pro stavební firmu

Týmový univerzitní projekt: z provozních dat fiktivní stavební firmy jsme v Google BigQuery postavili datový sklad ve třech vrstvách (bronze → silver → gold) a nad ním manažerský report v Power BI. Projekt získal maximální hodnocení.

![Star schéma gold vrstvy](model/gold_star_schema.png)

## Co projekt řeší

Vedení firmy chtělo odpovědi na pět otázek. Každé odpovídá jedna stránka reportu:

1. **Cash flow** – plníme plán příjmů a výdajů a které pohledávky po splatnosti vymáhat jako první?
2. **Mzdové náklady** – kde skutečné mzdy překračují plán, podle funkce, pobočky a zaměstnance?
3. **Spokojenost zákazníků** – jak se vyvíjí NPS a odkud přicházejí kritici?
4. **Kategorizace zákazníků** – odpovídá cenová kategorie a sleva skutečným tržbám zákazníka?
5. **KYC** – je některý zákazník na sankčním seznamu EU a kolik nám dluží? Tuto část jsme přidali nad rámec zadání.

Celý report je v [report/power_bi_report.pdf](report/power_bi_report.pdf).

## Architektura

| Vrstva | Skript | Obsah |
|---|---|---|
| Bronze | [sql/01_bronze_popisy.sql](sql/01_bronze_popisy.sql) | Surová data nahraná z CSV, ke všem tabulkám a sloupcům doplněné popisy |
| Silver | [sql/02_silver.sql](sql/02_silver.sql) | Očištěná a typově upravená data v dimenzionálním modelu: 13 dimenzí a 2 tabulky faktů |
| Gold | [sql/03_gold.sql](sql/03_gold.sql) | Denormalizované star schéma pro Power BI: 7 dimenzí, fakta `F_kontrakt` a `F_cashflow` |

Model silver vrstvy je v [model/silver_model.pdf](model/silver_model.pdf).

Několik rozhodnutí, která stojí za zmínku:

- **Dvě tabulky faktů.** `F_kontrakt` má jeden řádek na kontrakt (cena, faktura, úhrada, zpoždění, hodnocení NPS). `F_cashflow` spojuje příjmy a pět druhů výdajů (nájem, zdroje, mzdy, osobní výdaje, režie), plán i skutečnost, v jedné tabulce, takže plán a skutečnost lze porovnat jedním grafem.
- **Výpadek dat.** Za měsíce 4/2024–1/2025 chybí faktury, úhrady i skutečné příjmy a výdaje. Kalendářní dimenze je označuje příznakem `je_vypadek_dat` a report je ze srovnání vyřazuje.
- **Junk dimenze** `D_stav_uhrady` kombinuje „zaplaceno“ a „zaplaceno včas“ do jednoho klíče.
- **KYC kontrola nad rámec zadání.** Do bronze vrstvy jsme doplnili sankční seznam EU a zákazníky s ním porovnáváme v samostatné dimenzi `D_kyc_zakaznik`. Report pak ukazuje, kteří zákazníci se shodují se seznamem a kolik nezaplacených faktur u nich zůstává.

## Dokumentace dat

Ke skladu jsme v nástroji Dawiso vytvořili datový slovník a business glossary. Exporty jsou v repozitáři:

- [Datový slovník](docs/data_dictionary.md) – 61 tabulek a 409 sloupců ve všech třech vrstvách s popisem.
- [Business glossary](docs/business_glossary.md) – 39 ukazatelů z reportu: definice, výpočet, zdrojové sloupce, dimenze a DAX míra.

Popisy tabulek a sloupců jsou zapsané i přímo v BigQuery, takže je najdete ve všech třech SQL skriptech (`friendly_name` a `description`).

## Technologie

Google BigQuery (SQL), Power BI, Dawiso, dbdiagram.

## Spuštění

Skripty jsou psané pro BigQuery. Místo `your-gcp-project` doplňte ID vlastního projektu a spouštějte je v pořadí bronze → silver → gold. Zdrojová data nejsou součástí repozitáře, protože patří k zadání kurzu.
