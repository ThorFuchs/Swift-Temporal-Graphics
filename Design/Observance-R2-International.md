# Observance R2 — International holiday edition
Frozen 2024–2028, research as of 2026-12-16. Draft candidate, not an employment-law calendar.
R1 remains the default and is unchanged. R2 is explicitly selected. R2 preserves all 351
R1 records including source and admission basis; 418 new records are independently
calculated from named holiday rules. Every new preset is ruleProjection even for past
years: no claim of exhaustive historical validation or verified future schedule.
No third-party calendar DB, no network in Swift runtime, no new dependencies.
The extra 126 KB is a self-contained edition; duplication is deliberate for replay isolation.

| Preset | Scope | Source and exclusions |
|---|---|---|
| at-national | Austria federal | [ARG §7](https://www.ris.bka.gv.at/eli/bgbl/1983/144/P7/NOR40213419), no local or personal holidays |
| ch-federal-only | Switzerland federal holiday only | [Swiss government](https://www.ch.ch/de/arbeit/arbeitszeit/ferien--feiertage-und-arbeitsabwesenheiten/), no canton inference |
| ch-zh-cantonwide | Zurich canton, includes federal | [RLG §1](https://www.zh.ch/content/dam/zhweb/bilder-dokumente/themen/wirtschaft-arbeit/arbeitsbedingungen/lohn-arbeitsbedingungen/arbeitsinspektorat/ruhetags_und_ladenoeffnungsgesetz.pdf); [2026/27 official cross-check](https://www.zh.ch/de/wirtschaft-arbeit/arbeitsbedingungen/arbeitsssicherheit-gesundheitsschutz/arbeits-ruhezeiten/feiertage.html); no local days |
| it-national | Italy named national holidays | [Government list](https://presidenza.governo.it/ufficio_cerimoniale/cerimoniale/giornate.html), [Easter Sunday](https://www.italia.it/en/italy/practical-information/time-zones-and-public-holidays-italy), [law 151/2025](https://www.gazzettaufficiale.it/eli/id/2025/10/10/25G00153/SG) effective Jan 2026; no local patron saints or ordinary Sundays |
| se-national | Sweden named public holidays | [SFS 1989:253](https://www.riksdagen.se/sv/dokument-och-lagar/dokument/svensk-forfattningssamling/lag-1989253-om-allmanna-helgdagar_sfs-1989-253/); ordinary Sundays/eves excluded |
| no-national | Norway named holidays | [1/17 May law](https://www.arbeidstilsynet.no/regelverk/lover/lov-om-1-og-17-mai/), [government summary of Helligdagsfred §2](https://www.regjeringen.no/contentassets/e69c3a54464f411ea17dcea69e999ad8/no/pdfs/prp202620270034000dddpdfs.pdf); ordinary Sundays/eves excluded |
| dk-national | Denmark proper, core named holidays | [Workindenmark 2023 guide](https://workindenmark.dk/media/srelzvlu/wcag-welcome-to-denmark-2023-lille.pdf), [BEK 270/2023](https://www.retsinformation.dk/eli/lta/2023/270) abolishes Great Prayer Day from 2024; no ordinary Sundays, Palm Sunday (not consistently listed in official guides), Constitution Day, eves, bank-only closures, Greenland/Faroes |
| fi-national | Finland named church and nationwide holidays | [University Almanac Office](https://almanakka.helsinki.fi/fi/liputus-ja-juhlapaivat/); no eves, flag-only or regional days |

The source fields contain factual-rule provenance and legal reference links, not a
claim that the source website or a third-party calendar database is Apache licensed.
No source page text, tables or name-day catalogue are redistributed. Short customary
holiday names and independently computed dates only. Separate redistribution review
before release; Norway's Lovdata rights reference could not be opened during this
review. Published schedule evidence is still inherited only from R1.
Swiss federal-only and Zurich are alternatives, not additive layers.

## Name days — admission HOLD
Onomaverse advertises [CC BY 4.0](https://onomaverse.com/datasets) for its
1,720-row name-day calendar, but the upstream tradition, authority and rights chain
for each region have not been independently established. The [University of Helsinki
Almanac Office](https://almanakka.helsinki.fi/en/name-days/copyright-to-name-days/)
explicitly reserves rights to its Finnish and Finland-Swedish lists.
No name-day records imported. An explicit region/tradition, version, upstream
provenance and redistribution permission are admission prerequisites.

## Validation
Offline generation uses pinned Easter dates; independent witness recomputes dates with
Gregorian computus and compares all rows including same-day multiplicity. Norway
2027-05-17 retains both Constitution Day and Whit Monday. No weekend shifting for
new packs. R1 and R2 CI run in both configurations on macOS and Linux.
No changes to renderer, design tokens or graphical modes. Visual qualification of
combined layers is a separate wave; no new native pixel baselines claimed.
