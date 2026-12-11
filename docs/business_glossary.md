# Business glossary

Obchodní ukazatele z manažerského reportu: definice, výpočet, zdrojové sloupce gold vrstvy, dimenze a DAX míra v Power BI. Vytvořeno v nástroji Dawiso.

Ve všech ukazatelích ze skutečných dat je vyřazeno období 4/2024–1/2025, protože za něj chybí faktury, úhrady i skutečné příjmy a výdaje.

## Cash Flow

### Částka faktur zaplacených pozdě / dlužných

Fakturovaná částka faktur, které nebyly zaplaceny včas (zaplacené po splatnosti i dosud nezaplacené). Ukazuje, kolik peněz je vázáno v pozdních platbách.

**Výpočet:** Součet fakturované částky kontraktů se stavem „zaplaceno včas = Ne“.

**Zdroj (gold):** F_kontrakt.fakturovano_kc; D_stav_uhrady.zaplaceno_vcas

**Dimenze:** Zákazník, Obchodník, Pobočka

```dax
[Dluzna_Castka_Kc] = CALCULATE( SUM('F_kontrakt'[fakturovano_kc]), 'D_stav_uhrady'[zaplaceno_vcas] = "Ne" )
```

### Čisté cash flow – plán

Plánované příjmy minus plánované výdaje podle knihy pohledávek a závazků. Slouží k porovnání se skutečností.

**Výpočet:** Součet částek se znaménkem za doklady se scénářem Plán.

**Zdroj (gold):** F_cashflow.castka_kc; D_druh_operace.scenar

**Dimenze:** Datum, Druh operace, Pobočka

```dax
[Cashflow_Plan] = CALCULATE( SUM('F_cashflow'[castka_kc]), 'D_druh_operace'[scenar] = "Plán" )
```

### Čisté cash flow – skutečnost

Skutečné příjmy minus skutečné výdaje. Ve vnitřní metodice Firmy X se čisté cash flow používá jako ukazatel zisku.

**Výpočet:** Součet částek se znaménkem (příjem +, výdaj −) za doklady se scénářem Skutečnost.

**Zdroj (gold):** F_cashflow.castka_kc (se znaménkem); D_druh_operace.scenar

**Dimenze:** Datum, Druh operace, Pobočka

```dax
[Cashflow_Skutecnost] = CALCULATE( SUM('F_cashflow'[castka_kc]), 'D_druh_operace'[scenar] = "Skutečnost" )
```

### Maximální zpoždění úhrady

Nejdelší zpoždění úhrady faktury ve výběru – ukazuje nejrizikovější dlužníky.

**Výpočet:** Maximum počtu dní zpoždění u kontraktů se stavem „zaplaceno včas = Ne“.

**Zdroj (gold):** F_kontrakt.dny_zpozdeni; D_stav_uhrady.zaplaceno_vcas

**Dimenze:** Zákazník, Obchodník, Pobočka

```dax
[Max_Zpozdeni_Dny] = CALCULATE( MAX('F_kontrakt'[dny_zpozdeni]), 'D_stav_uhrady'[zaplaceno_vcas] = "Ne" )
```

### Počet faktur po splatnosti

Kolik faktur nebylo zaplaceno včas.

**Výpočet:** Počet kontraktů se stavem „zaplaceno včas = Ne“.

**Zdroj (gold):** F_kontrakt; D_stav_uhrady.zaplaceno_vcas

**Dimenze:** Zákazník, Obchodník, Pobočka

```dax
[Pocet_Faktur_Po_Splatnosti] = CALCULATE( COUNTROWS('F_kontrakt'), 'D_stav_uhrady'[zaplaceno_vcas] = "Ne" )
```

### Podíl pozdních úhrad

Jaká část vystavených faktur nebyla zákazníkem zaplacena do data splatnosti. Měří platební morálku zákazníků.

**Výpočet:** Počet kontraktů se stavem „zaplaceno včas = Ne“ děleno počtem kontraktů, ke kterým byla vystavena faktura.

**Zdroj (gold):** F_kontrakt.idfaktury; D_stav_uhrady.zaplaceno_vcas

**Dimenze:** Zákazník, Obchodník, Cenová kategorie, Pobočka, Zdroj

```dax
[% Zpozdenych faktur] =
    VAR CelkemSFakturou = CALCULATE( COUNTROWS('F_kontrakt'), NOT ISBLANK('F_kontrakt'[idfaktury]) )
    VAR Zpozdene = CALCULATE( COUNTROWS('F_kontrakt'), 'D_stav_uhrady'[zaplaceno_vcas] = "Ne" ) + 0
    RETURN DIVIDE(Zpozdene, CelkemSFakturou, 0)
```

### Podíl úhrad včas

Jaká část vystavených faktur byla zaplacena nejpozději v den splatnosti. Doplněk k podílu pozdních úhrad.

**Výpočet:** 1 minus Podíl pozdních úhrad.

**Zdroj (gold):** viz Podíl pozdních úhrad

**Dimenze:** Zákazník, Obchodník, Cenová kategorie, Pobočka, Zdroj

```dax
[% Zaplacenych vcas] = 1 - [% Zpozdenych faktur]

[% Zpozdenych faktur] =
    VAR CelkemSFakturou = CALCULATE( COUNTROWS('F_kontrakt'), NOT ISBLANK('F_kontrakt'[idfaktury]) )
    VAR Zpozdene = CALCULATE( COUNTROWS('F_kontrakt'), 'D_stav_uhrady'[zaplaceno_vcas] = "Ne" ) + 0
    RETURN DIVIDE(Zpozdene, CelkemSFakturou, 0)
```

### Příjmy – skutečnost

Peníze, které Firma X skutečně přijal od zákazníků za kontrakty ve zvoleném období. Základní složka cash flow.

**Výpočet:** Součet absolutních částek dokladů, které jsou skutečností (ne plánem) a mají směr toku Příjem.

**Zdroj (gold):** F_cashflow.abs_castka_kc; D_druh_operace.scenar, D_druh_operace.tok

**Dimenze:** Datum, Pobočka, Zákazník, Obchodník, Cenová kategorie, Zdroj

```dax
[Prijmy_Absolutni] = CALCULATE( SUM('F_cashflow'[abs_castka_kc]), 'D_druh_operace'[scenar] = "Skutečnost", 'D_druh_operace'[tok] = "Příjem" )
```

### Průměrné zpoždění úhrady

O kolik dní v průměru zákazníci platí po splatnosti (jen faktury zaplacené pozdě nebo nezaplacené).

**Výpočet:** Průměr počtu dní zpoždění u kontraktů se stavem „zaplaceno včas = Ne“. Dny zpoždění jsou v Gold předpočítány (datum úhrady − datum splatnosti).

**Zdroj (gold):** F_kontrakt.dny_zpozdeni; D_stav_uhrady.zaplaceno_vcas

**Dimenze:** Zákazník, Obchodník, Pobočka

```dax
[Prumerna_Doba_Zpozdeni_Dny] = CALCULATE( AVERAGE('F_kontrakt'[dny_zpozdeni]), 'D_stav_uhrady'[zaplaceno_vcas] = "Ne" )
```

### Výdaje – skutečnost

Peníze, které Firma X skutečně zaplatil – nájem, výdaje na zdroje, mzdy, osobní výdaje zaměstnanců a režie.

**Výpočet:** Součet absolutních částek dokladů se scénářem Skutečnost a směrem toku Výdaj.

**Zdroj (gold):** F_cashflow.abs_castka_kc; D_druh_operace.scenar, D_druh_operace.tok

**Dimenze:** Datum, Druh operace, Pobočka, Zaměstnanec, Funkce, Zdroj

```dax
[Vydaje_Absolutni] = CALCULATE( SUM('F_cashflow'[abs_castka_kc]), 'D_druh_operace'[scenar] = "Skutečnost", 'D_druh_operace'[tok] = "Výdaj" )
```

## Mzdové náklady

### Mzdy – plán (Kč)

Plánované mzdové náklady za zvolené období.

**Výpočet:** Součet absolutních částek dokladů s druhem operace Mzdy (idoper = 3) a scénářem Plán (idskut = 2).

**Zdroj (gold):** F_cashflow.abs_castka_kc; D_druh_operace.idoper, idskut

**Dimenze:** Datum, Zaměstnanec, Funkce, Pobočka

```dax
[Mzdy plán] = CALCULATE ( SUM ( F_cashflow[abs_castka_kc] ), D_druh_operace[idoper] = 3, D_druh_operace[idskut] = 2 )
```

### Mzdy – skutečnost (Kč)

Skutečně vyplacené mzdy zaměstnancům za zvolené období.

**Výpočet:** Součet absolutních částek dokladů s druhem operace Mzdy (idoper = 3) a scénářem Skutečnost (idskut = 1).

**Zdroj (gold):** F_cashflow.abs_castka_kc; D_druh_operace.idoper, idskut

**Dimenze:** Datum, Zaměstnanec, Funkce, Pobočka

```dax
[Mzdy skutečnost] = CALCULATE ( SUM ( F_cashflow[abs_castka_kc] ), D_druh_operace[idoper] = 3, D_druh_operace[idskut] = 1 )
```

### Odchylka mezd od plánu

O kolik procent skutečně vyplacené mzdy převyšují plán. Kladná hodnota = překročení mzdového plánu.

**Výpočet:** (Mzdy – skutečnost − Mzdy – plán) / Mzdy – plán.

**Zdroj (gold):** viz Mzdy – skutečnost a Mzdy – plán

**Dimenze:** Datum, Zaměstnanec, Funkce, Pobočka

```dax
DIVIDE ( [Mzdy skutečnost(Kč)] - [Mzdy plán(Kč)], [Mzdy plán(Kč)] )
```

### Počet zaměstnanců

Počet zaměstnanců ve zvoleném výběru (pobočka, funkce).

**Výpočet:** Počet různých identifikátorů zaměstnance.

**Zdroj (gold):** D_zamestnanec.idzam

**Dimenze:** Zaměstnanec, Funkce, Pobočka

```dax
[Zaměstnanci] = COUNTROWS (VALUES ( D_zamestnanec[idzam] ))
```

### Zaměstnanci nad mzdovým plánem

Počet zaměstnanců, jejichž skutečná mzda překročila plán o více než 5 %. Hranice 5 % je tolerance stanovená týmem.

**Výpočet:** Počet zaměstnanců, u kterých je Odchylka mezd od plánu > 0,05.

**Zdroj (gold):** D_zamestnanec.idzam; míra Odchylka mezd %

**Dimenze:** Funkce, Pobočka

```dax
[Zaměstnanci nad plánem] = COUNTROWS ( FILTER ( VALUES ( D_zamestnanec[idzam] ), [Odchylka mezd %] > 0.05) )
```

## Spokojenost

### Net Promoter Score (NPS)

Standardní ukazatel loajality zákazníků: podíl promotérů (odpověď 9–10) minus podíl kritiků (1–6). Rozsah −100 až +100; záporná hodnota znamená víc kritiků než promotérů.

**Výpočet:** (počet hodnocení „Promotér“ − počet hodnocení „Kritik“) / Počet hodnocení × 100. Skupina je uložena ve sloupci nps_skupina.

**Zdroj (gold):** F_kontrakt.nps_odpoved_1_10, nps_skupina, datum_hodnoceni

**Dimenze:** Datum hodnocení, Zákazník, Obchodník, Pobočka, Typ zdroje, Cenová kategorie

```dax
[NPS index] =
    VAR Pocet = [Počet hodnocení]
    VAR Promoteri = CALCULATE ( [Počet hodnocení], F_kontrakt[nps_skupina] = "Promotér" )
    VAR Kritici = CALCULATE ( [Počet hodnocení], F_kontrakt[nps_skupina] = "Kritik" )
    RETURN DIVIDE ( Promoteri - Kritici, Pocet ) * 100

[Počet hodnocení] = CALCULATE ( COUNT ( F_kontrakt[nps_odpoved_1_10] ), USERELATIONSHIP ( F_kontrakt[datum_hodnoceni], D_datum[datum] ) )
```

### Počet hodnocení

Kolik kontraktů zákazníci ohodnotili v dotazníku spokojenosti (otázka na doporučení, škála 1–10).

**Výpočet:** Počet vyplněných odpovědí NPS; období se určuje podle data hodnocení.

**Zdroj (gold):** F_kontrakt.nps_odpoved_1_10, F_kontrakt.datum_hodnoceni

**Dimenze:** Datum hodnocení, Zákazník, Obchodník, Pobočka, Typ zdroje

```dax
[Počet hodnocení] = CALCULATE ( COUNT ( F_kontrakt[nps_odpoved_1_10] ), USERELATIONSHIP ( F_kontrakt[datum_hodnoceni], D_datum[datum] ) )
```

### Podíl kritiků

Jaká část hodnotících zákazníků je nespokojená (odpověď 1–6).

**Výpočet:** Počet hodnocení ve skupině „Kritik“ / Počet hodnocení.

**Zdroj (gold):** F_kontrakt.nps_skupina, datum_hodnoceni

**Dimenze:** Datum hodnocení, Zákazník, Obchodník, Pobočka, Typ zdroje

```dax
[Podíl kritiků] = DIVIDE ( CALCULATE ( [Počet hodnocení], F_kontrakt[nps_skupina] = "Kritik" ), [Počet hodnocení] )
```

### Průměrné hodnocení

Průměrná odpověď zákazníků na otázku, zda by Firmu X doporučili (1 = určitě ne, 10 = určitě ano).

**Výpočet:** Průměr odpovědí NPS 1–10 podle data hodnocení.

**Zdroj (gold):** F_kontrakt.nps_odpoved_1_10, F_kontrakt.datum_hodnoceni

**Dimenze:** Datum hodnocení, Zákazník, Obchodník, Pobočka, Typ zdroje

```dax
[Průměrné hodnocení] = CALCULATE ( AVERAGE ( F_kontrakt[nps_odpoved_1_10] ), USERELATIONSHIP ( F_kontrakt[datum_hodnoceni], D_datum[datum] ) )
```

## Kategorizace zákazníků

### Aktivní zákazníci

Počet zákazníků, kteří ve zvoleném období zahájili alespoň jeden kontrakt.

**Výpočet:** Tržby kategorie / Tržby všech zobrazených kategorií.

**Zdroj (gold):** F_kontrakt.cena_kontraktu_kc; D_zakaznik.kategorie

**Dimenze:** Cenová kategorie

```dax
[Podíl na tržbách %] = DIVIDE ( [Tržby], CALCULATE ( [Tržby], ALLSELECTED ( D_zakaznik[kategorie] ) ) )
```

### Index vůči kategorii

Jak si zákazník stojí proti průměrnému zákazníkovi své aktuální cenové kategorie. 1,00 = přesně průměr, 2,00 = dvojnásobek, 0,50 = polovina.

**Výpočet:** Tržby zákazníka / Průměrné tržby na zákazníka v jeho aktuální kategorii (kategorie určená podle sleva_pct aktuální verze zákazníka).

**Zdroj (gold):** F_kontrakt.cena_kontraktu_kc; D_zakaznik.sleva_pct, aktualni

**Dimenze:** Zákazník

```dax
[Index vůči kategorii] = DIVIDE ( [Tržby], [Ø tržby vlastní kategorie] )

[Ø tržby vlastní kategorie] =
    VAR _s = CALCULATE ( MAX ( D_zakaznik[sleva_pct] ), D_zakaznik[aktualni] = TRUE () )
    RETURN IF ( NOT ISBLANK ( _s ), CALCULATE ( [Ø tržby na zákazníka], REMOVEFILTERS ( D_zakaznik ), D_zakaznik[sleva_pct] = _s ) )
```

### Noví / odešlí zákazníci

Kolik zákazníků ve zvoleném období přibylo (první kontrakt) a kolik odešlo (zmizeli ze snímku zákazníků). Ukazuje, jak se mění zákaznická báze, i když se kategorie nemění.

**Výpočet:** Noví = počet zákazníků, jejichž první kontrakt vůbec (MIN datum_od přes celou historii) spadá do zvoleného období. Odešlí = počet zákazníků, kteří nemají aktuální verzi v D_zakaznik (chybí v posledním snímku) a jejich poslední verze skončila (platny_do) ve zvoleném období.

**Zdroj (gold):** F_kontrakt.datum_od; D_zakaznik.idzak, aktualni, platny_do

**Dimenze:** Cenová kategorie, Obchodník

```dax
[KPI Noví / odešlí] = FORMAT ( [Noví zákazníci], "0" ) & " / " & FORMAT ( [Odešlí zákazníci], "0" )

[Noví zákazníci] =
    VAR _od = MIN ( D_datum[datum] )
    VAR _do = MAX ( D_datum[datum] )
    RETURN COUNTROWS ( FILTER ( VALUES ( D_zakaznik[idzak] ),
    VAR _prvni = CALCULATE ( MIN ( F_kontrakt[datum_od] ), REMOVEFILTERS ( D_datum ), ALLEXCEPT ( D_zakaznik, D_zakaznik[idzak] ) )
    RETURN _prvni >= _od && _prvni <= _do ) ) + 0

[Odešlí zákazníci] =
    VAR _od = MIN ( D_datum[datum] )
    VAR _do = MAX ( D_datum[datum] )
    RETURN COUNTROWS ( FILTER ( VALUES ( D_zakaznik[idzak] ),
    VAR _akt = CALCULATE ( COUNTROWS ( D_zakaznik ), ALLEXCEPT ( D_zakaznik, D_zakaznik[idzak] ), D_zakaznik[aktualni] = TRUE () )
    VAR _konec = CALCULATE ( MAX ( D_zakaznik[platny_do] ), ALLEXCEPT ( D_zakaznik, D_zakaznik[idzak] ) )
    RETURN _akt = 0 && _konec >= _od && _konec <= _do ) ) + 0
```

### Počet kontraktů

Kolik kontraktů zákazníci zahájili ve zvoleném období.

**Výpočet:** Počet řádků F_kontrakt podle data zahájení kontraktu.

**Zdroj (gold):** F_kontrakt, F_kontrakt.datum_od

**Dimenze:** Cenová kategorie, Zákazník, Obchodník

```dax
[Počet kontraktů] = CALCULATE ( COUNTROWS ( F_kontrakt ), USERELATIONSHIP ( F_kontrakt[datum_od], D_datum[datum] ) )
```

### Podíl kategorie na slevách

Jaký podíl všech poskytnutých slev čerpá daná cenová kategorie. Pokud je vyšší než její podíl na tržbách, kategorie dostává slevy nepřiměřeně.

**Výpočet:** Poskytnutá sleva kategorie / Poskytnutá sleva všech zobrazených kategorií.

**Zdroj (gold):** F_kontrakt.cena_kontraktu_kc; D_zakaznik.kategorie, sleva_pct

**Dimenze:** Cenová kategorie

```dax
[Podíl na slevách %] = DIVIDE ( [Odhad slevy], CALCULATE ( [Odhad slevy], ALLSELECTED ( D_zakaznik[kategorie] ) ) )
```

### Podíl kategorie na tržbách

Jaký podíl celkových tržeb přináší daná cenová kategorie.

**Výpočet:** Tržby kategorie / Tržby všech zobrazených kategorií.

**Zdroj (gold):** F_kontrakt.cena_kontraktu_kc; D_zakaznik.kategorie

**Dimenze:** Cenová kategorie

```dax
[Podíl na tržbách %] = DIVIDE ( [Tržby], CALCULATE ( [Tržby], ALLSELECTED ( D_zakaznik[kategorie] ) ) )
```

### Podíl odešlých zákazníků

Jaká část zákazníků dané kategorie odešla. Pokud vyšší kategorie (větší sleva) neodcházejí méně, sleva nekupuje loajalitu.

**Výpočet:** Odešlí zákazníci / počet všech zákazníků (idzak) ve výběru.

**Zdroj (gold):** D_zakaznik.idzak, aktualni, platny_do

**Dimenze:** Cenová kategorie

```dax
[Podíl odešlých %] = DIVIDE ( [Odešlí zákazníci], DISTINCTCOUNT ( D_zakaznik[idzak] ) )

[Odešlí zákazníci] =
    VAR _od = MIN ( D_datum[datum] )
    VAR _do = MAX ( D_datum[datum] )
    RETURN COUNTROWS ( FILTER ( VALUES ( D_zakaznik[idzak] ),
    VAR _akt = CALCULATE ( COUNTROWS ( D_zakaznik ), ALLEXCEPT ( D_zakaznik, D_zakaznik[idzak] ), D_zakaznik[aktualni] = TRUE () )
    VAR _konec = CALCULATE ( MAX ( D_zakaznik[platny_do] ), ALLEXCEPT ( D_zakaznik, D_zakaznik[idzak] ) )
    RETURN _akt = 0 && _konec >= _od && _konec <= _do ) ) + 0
```

### Podíl úhrad včas (kategorizace)

Jaká část faktur zákazníků dané kategorie byla zaplacena včas. Slouží k porovnání platební morálky mezi kategoriemi – vyšší kategorie by měla platit lépe.

**Výpočet:** Počet kontraktů se stavem „zaplaceno včas = Ano“ (idvcas = 1) / počet kontraktů se stavem Ano nebo Ne (idvcas ∈ {1, 2}); podle data zahájení kontraktu.

**Zdroj (gold):** F_kontrakt.stav_uhrady_key → D_stav_uhrady.idvcas; F_kontrakt.datum_od

**Dimenze:** Cenová kategorie, Obchodník

```dax
[Podíl úhrad včas %] =
    VAR _ano = CALCULATE ( COUNTROWS ( F_kontrakt ), D_stav_uhrady[idvcas] = 1, USERELATIONSHIP ( F_kontrakt[datum_od], D_datum[datum] ) )
    VAR _ne = CALCULATE ( COUNTROWS ( F_kontrakt ), D_stav_uhrady[idvcas] = 2, USERELATIONSHIP ( F_kontrakt[datum_od], D_datum[datum] ) )
    RETURN DIVIDE ( _ano, _ano + _ne )
```

### Poskytnutá sleva (odhad)

Odhad, kolik peněz Firma X za zvolené období „odpustil“ zákazníkům díky slevám cenových kategorií. Je to odhad – zdroj neukládá ceníkovou cenu kontraktu.

**Výpočet:** Pro každý kontrakt: cena × sleva / (1 − sleva), kde sleva = sleva cenové kategorie zákazníka (0 %, 5 %, 10 %, 15 %); výsledek se sečte. Vychází z toho, že sjednaná cena je už po slevě, tedy ceníková cena = cena / (1 − sleva).

**Zdroj (gold):** F_kontrakt.cena_kontraktu_kc, F_kontrakt.datum_od; D_zakaznik.sleva_pct

**Dimenze:** Cenová kategorie, Zákazník, Obchodník

```dax
[Odhad slevy] = CALCULATE ( SUMX ( F_kontrakt,
    VAR _s = RELATED ( D_zakaznik[sleva_pct] )
    VAR _s1 = IF ( _s > 1, _s / 100, _s )
    RETURN DIVIDE ( F_kontrakt[cena_kontraktu_kc] * _s1, 1 - _s1 ) ), USERELATIONSHIP ( F_kontrakt[datum_od], D_datum[datum] ) )
```

### Průměrné tržby na zákazníka

Kolik v průměru za zvolené období utratí jeden aktivní zákazník. Při správné kategorizaci by měl růst s výší slevy (Normal < Malozákazník < Velkozákazník < VIP).

**Výpočet:** Tržby kategorie / Tržby všech zobrazených kategorií.

**Zdroj (gold):** F_kontrakt.cena_kontraktu_kc; D_zakaznik.kategorie

**Dimenze:** Cenová kategorie

```dax
[Podíl na tržbách %] = DIVIDE ( [Tržby], CALCULATE ( [Tržby], ALLSELECTED ( D_zakaznik[kategorie] ) ) )
```

### Průměrné zpoždění úhrady (kategorizace)

O kolik dní v průměru platí po splatnosti zákazníci dané kategorie (jen pozdní platby).

**Výpočet:** Průměr F_kontrakt.dny_zpozdeni u kontraktů se stavem „zaplaceno včas = Ne“ (idvcas = 2); podle data zahájení kontraktu.

**Zdroj (gold):** F_kontrakt.dny_zpozdeni, datum_od; D_stav_uhrady.idvcas

**Dimenze:** Cenová kategorie, Obchodník

```dax
[Ø zpoždění úhrady] = CALCULATE ( AVERAGE ( F_kontrakt[dny_zpozdeni] ), D_stav_uhrady[idvcas] = 2, USERELATIONSHIP ( F_kontrakt[datum_od], D_datum[datum] ) )
```

### Signál nesouladu kategorie

Doporučení k překategorizaci zákazníka. ▲ = zákazník má tržby aspoň jako průměrný zákazník vyšší kategorie → kandidát na vyšší kategorii. ▼ = zákazník má slevu, ale tržby jen na úrovni průměru nižší kategorie (nebo žádné) → sleva není opodstatněná. Prázdné = kategorie odpovídá.

**Výpočet:** Kategorie se seřadí podle výše slevy (sleva_pct). Tržby zákazníka se porovnají s Průměrnými tržbami na zákazníka sousední vyšší a nižší kategorie: ≥ průměr vyšší → ▲; sleva > 0 a žádné tržby → ▼; ≤ průměr nižší → ▼.

**Zdroj (gold):** F_kontrakt.cena_kontraktu_kc; D_zakaznik.sleva_pct, aktualni

**Dimenze:** Zákazník, Obchodník, Cenová kategorie

```dax
[Signál] =
    VAR _s = CALCULATE ( MAX ( D_zakaznik[sleva_pct] ), D_zakaznik[aktualni] = TRUE () )
    VAR _t = [Tržby]
    VAR _sVyssi = CALCULATE ( MIN ( D_zakaznik[sleva_pct] ), REMOVEFILTERS ( D_zakaznik ), D_zakaznik[sleva_pct] > _s )
    VAR _sNizsi = CALCULATE ( MAX ( D_zakaznik[sleva_pct] ), REMOVEFILTERS ( D_zakaznik ), D_zakaznik[sleva_pct] < _s )
    VAR _prumVyssi = IF ( NOT ISBLANK ( _sVyssi ), CALCULATE ( [Ø tržby na zákazníka], REMOVEFILTERS ( D_zakaznik ), D_zakaznik[sleva_pct] = _sVyssi ) )
    VAR _prumNizsi = IF ( NOT ISBLANK ( _sNizsi ), CALCULATE ( [Ø tržby na zákazníka], REMOVEFILTERS ( D_zakaznik ), D_zakaznik[sleva_pct] = _sNizsi ) )
    RETURN SWITCH ( TRUE (), ISBLANK ( _s ), BLANK (), NOT ISBLANK ( _prumVyssi ) && _t >= _prumVyssi, "▲ Kandidát na vyšší kategorii", _s > 0 && ISBLANK ( _t ), "▼ Sleva bez tržeb za období", NOT ISBLANK ( _prumNizsi ) && _t <= _prumNizsi, "▼ Tržby na úrovni nižší kategorie", BLANK () )
```

### Sleva v % tržeb

Jakou část tržeb představuje poskytnutá sleva.

**Výpočet:** Poskytnutá sleva / Tržby.

**Zdroj (gold):** viz Odhad slevy a Tržby

**Dimenze:** Cenová kategorie

```dax
[Podíl slevy na tržbách %] = DIVIDE ( [Odhad slevy], [Tržby] )
```

### Tržby

Hodnota kontraktů, které zákazníci zahájili ve zvoleném období. Základ pro hodnocení, zda cenová kategorie odpovídá skutečné hodnotě zákazníka.

**Výpočet:** Součet sjednané ceny kontraktů podle data zahájení kontraktu (vazba F_kontrakt.datum_od → D_datum).

**Zdroj (gold):** F_kontrakt.cena_kontraktu_kc, F_kontrakt.datum_od

**Dimenze:** Cenová kategorie, Zákazník, Obchodník, Pobočka obchodníka

```dax
[Tržby] = CALCULATE ( SUM ( F_kontrakt[cena_kontraktu_kc] ), USERELATIONSHIP ( F_kontrakt[datum_od], D_datum[datum] ) )
```

### Zákazníci s nesouladem kategorie

Počet zákazníků, kterým se mezi snímky zákazníků (původní stav → 31. 12. 2025 → 31. 8. 2026) změnila cenová kategorie. Hodnota 0 při velkém nesouladu znamená, že kategorie se nepřezkoumávají.

**Výpočet:** Čitatel: počet aktuálních zákazníků (D_zakaznik.aktualni = TRUE), u kterých Signál není prázdný. Jmenovatel: počet aktuálních zákazníků.

**Zdroj (gold):** D_zakaznik.idzak, aktualni; míra Signál

**Dimenze:** Cenová kategorie, Obchodník

```dax
[KPI Nesoulad] = FORMAT ( [Zákazníci s nesouladem], "0" ) & " z " & FORMAT ( [Aktuální zákazníci], "0" )

[Zákazníci s nesouladem] = COUNTROWS ( FILTER ( CALCULATETABLE ( VALUES ( D_zakaznik[idzak] ), D_zakaznik[aktualni] = TRUE () ), NOT ISBLANK ( [Signál] ) ) ) + 0

[Aktuální zákazníci] = CALCULATE ( DISTINCTCOUNT ( D_zakaznik[idzak] ), D_zakaznik[aktualni] = TRUE () )
```

### Změny kategorie

Počet zákazníků, kterým se mezi snímky zákazníků (původní stav → 31. 12. 2025 → 31. 8. 2026) změnila cenová kategorie. Hodnota 0 při velkém nesouladu znamená, že kategorie se nepřezkoumávají.

**Výpočet:** Počet zákazníků (idzak), kteří mají v D_zakaznik (historie SCD2) více než jednu různou hodnotu kategorie.

**Zdroj (gold):** D_zakaznik.idzak, kategorie (všechny verze SCD2)

**Dimenze:** Cenová kategorie, Obchodník

```dax
[Změny kategorie] = COUNTROWS ( FILTER ( VALUES ( D_zakaznik[idzak] ), CALCULATE ( DISTINCTCOUNT ( D_zakaznik[kategorie] ), ALLEXCEPT ( D_zakaznik, D_zakaznik[idzak] ) ) > 1 ) ) + 0
```

## KYC

### Kreditní limit

Schválený kreditní limit zákazníka – do jaké výše smí mít neuhrazené faktury. V reportu se porovnává s nezaplacenou částkou: nezaplaceno nad limitem = limit nebyl hlídán. Na stránce KYC se počítá jen za zákazníky se shodou se sankčním seznamem EU (filtr D_zakaznik.kyc_stav = „Shoda se sankčním seznamem“), za celé období.

**Výpočet:** Pro každého zákazníka (idzak) se vezme jeho kreditní limit (kredit_kc, při více verzích SCD2 maximum) a limity zákazníků se sečtou.

**Zdroj (gold):** D_zakaznik.idzak, kredit_kc

**Dimenze:** Zákazník, Obchodník, Pobočka, Cenová kategorie, KYC stav

```dax
[Kreditní limit] = SUMX ( VALUES ( D_zakaznik[idzak] ), CALCULATE ( MAX ( D_zakaznik[kredit_kc] ) ) )
```

### Nezaplacené faktury

Fakturovaná částka faktur, které dosud nebyly zaplaceny. U sankcionovaných zákazníků jde o pohledávky, které Firma X nesmí inkasovat – reálně jsou ztracené. Na stránce KYC se počítá jen za zákazníky se shodou se sankčním seznamem EU (filtr D_zakaznik.kyc_stav = „Shoda se sankčním seznamem“), za celé období.

**Výpočet:** Součet fakturované částky kontraktů, u kterých chybí datum zaplacení.

**Zdroj (gold):** F_kontrakt.fakturovano_kc, F_kontrakt.datum_zaplaceni

**Dimenze:** Zákazník, Obchodník, Pobočka, Cenová kategorie, KYC stav

```dax
[Nezaplaceno] = CALCULATE ( SUM ( F_kontrakt[fakturovano_kc] ), ISBLANK ( F_kontrakt[datum_zaplaceni] ) )
```

### Přímá ztráta (náklady kontraktů)

Plánované náklady na pronájem zdrojů (stroje, auta, pracovní čety) potřebné pro kontrakty zákazníka. U sankcionovaných zákazníků jsou to náklady, ke kterým Firma X nedostane výnos. Na stránce KYC se počítá jen za zákazníky se shodou se sankčním seznamem EU (filtr D_zakaznik.kyc_stav = „Shoda se sankčním seznamem“), za celé období.

**Výpočet:** Součet částek dokladů s druhem operace Zdroje (idoper = 2) a scénářem Plán. Částka výdaje je v castka_kc záporná, proto se součet násobí −1.

**Zdroj (gold):** F_cashflow.castka_kc; D_druh_operace.idoper, scenar

**Dimenze:** Datum, Zákazník, Obchodník, Zdroj, Typ zdroje, KYC stav

```dax
[Náklady kontraktů] = CALCULATE ( -SUM ( F_cashflow[castka_kc] ), D_druh_operace[idoper] = 2, D_druh_operace[scenar] = "Plán" )
```

### Zákazníci se sankční shodou

Počet zákazníků Firmy X, kteří se shodují se sankčním seznamem EU (nařízení 269/2014). S těmito zákazníky Firma X nesmí obchodovat – je třeba ukončit spolupráci. Na stránce KYC se počítá jen za zákazníky se shodou se sankčním seznamem EU (filtr D_zakaznik.kyc_stav = „Shoda se sankčním seznamem“), za celé období.

**Výpočet:** Počet různých zákazníků (idzak) v D_zakaznik. Shoda se sankčním seznamem je uložena v D_zakaznik.kyc_stav (a jméno ze seznamu v sankce_shoda).

**Zdroj (gold):** D_zakaznik.idzak, kyc_stav, sankce_shoda

**Dimenze:** Zákazník, Obchodník, Pobočka, Cenová kategorie, KYC stav

```dax
[Počet zákazníků] = DISTINCTCOUNT ( D_zakaznik[idzak] )
```
