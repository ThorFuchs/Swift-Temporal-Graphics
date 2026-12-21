# TG10 — Design system for month and year sheets

Status: workstream. Wave TG10a implemented, TG10b–TG10d planned.

Source: draft E1, `Design/TG10/Gestaltungssystem-Monat-Jahr-E1.md`
(18 Dec 2026, German). The draft's Python prototype and previews are the
reference; numbers here cite its sections (§).

## Decisions

| Question (draft §13) | Decision |
|---|---|
| Fitting policy | **Compensate by default** (Thorsten, 21 Dec 2026). `SheetFitting.standard` = `.compensate(maxStage: 4)`: stages 1–4 only as far as u_ideal needs, every applied stage in the `SheetLayoutReport`. `.refuse` remains as an explicit policy (stage 0 only). Stage 5 (preset change) is never taken silently: `SheetLayoutError.doesNotFit(report)` names the bottleneck, deficit and suggested fallback preset. `Content-and-Layout.md` is updated accordingly. |
| Relative u or absolute tokens | Relative u for TG10 profiles. A0 tokens stay for TG04–TG08. At u = 12.4 pt the day number is ≈ the A0 `day 17`. |
| Year columns (TG06 ≤ 3) | TG06 stays unchanged. TG10b adds year views with the column choice of §10.2 as new profiles. |
| Week-number column | Admitted as a preset option for TG10 month sheets (Thursday rule, §8.2). |
| Marker reserve vs. typographic cell demand | TG10a sheets admit structure and highlight only. Annotation needs the marker reserve as an extra term of the cell demand (TG10c). |
| Fonts | The standard sans of the shared font catalogue (Swift-Fonts, selector `sans.source`): **Source Sans 3**, static faces (Thorsten, 21 Dec 2026: no Noto for TG10). Roles per §6.1 via `SheetTypefaces`: day Medium (screen) / Regular (print), weekday and title SemiBold, week number and title year Regular. `PinnedCoreTextFonts.bundled(catalogFaces:)` admits catalogue faces byte-verified by `FontCatalog.verify`. No tnum yet: the cell demand uses the measured widest day number 1–31 (§6.3). Variable families (Inter, Montserrat from `FontPackSans`) need axis support first. Cap height comes from the provider (`CapHeightMeasuring`). |

## Waves

**TG10a — month sheet (this wave).** `SheetMonth` (cells, ISO week of each
row's Thursday for any week start, weekday forms wide/short/narrow with the
wide name as accessible name, full and CLDR-abbreviated month name).
`SheetLegibility` (screen bands; print from viewing distance: 0.20° / 0.33° /
1.6 × ideal; label floors 0.13° / 0.12°). `SheetPreset` `compact`, `generous`,
`wallPrint`, `yearTile` with the §3.2/§6.2 tokens. `MonthSheetLayout`: largest
u by bisection, stage 0 cell ratio, stage 1 spacing and stage 2 padding
(continuous, relaxed back to the minimum needed), stage 3a weekday form, 3b
title size then abbreviation, stage 4 all roles proportionally down to u_min,
stage 5 report. Remaining area: cells to k_max within the ratio band, then
gaps (g_y only in `fill`), then margins, v-align top. Row modes `fill`,
`natural6`, `fixed6`. `MonthSheetRenderer` draws field cells (compact) or rule
cells (folio), title with lighter year, week column on the day-number
baseline, Sunday emphasis. Specimens: `swift run temporal-sheet-specimens DIR`
(macOS): 15 cases incl. the A3 wall print as PDF and the 164 pt bottleneck as
a report-only entry.

**TG10b — year views.** Month tile = month with margin 0, `yearTile`,
`fixed6`, shared tile size and title size (all 12 abbreviated or none),
tile gap G ≥ 3·max(g_x, g_y), year title, column choice over {1,2,3,4,6}
(sheet: largest u*; scroll: most columns reaching u_ideal), weekday reserve
for mixed visibility (§8.3), 1 × 12 with alternating side image.

**TG10c — decoration zones.** Band top / between (3:1 → 4:1 → 5:1 → 7:1 in
stage 3c, max share), side image (40 % → 22 %), marker strip, frame line or
painted band, corner zones with grow-in, title zone ending before a corner.
Labelled placeholders in target ratio; image admission rules (§9.3) as
report warnings. Marker reserve for annotation mode.

**TG10d — flexible formats, print and JSON.** Flexible mode (min/ideal/max
per axis; width only, height only, §3.4), v-align optical/center, optical
margin alignment of titles (needs ink side bearings from the provider),
the A3 print sample qualification, and the TG10 profiles in the `temporal`
DiagramKit language (`TemporalDiagrams`, new profile ids, `fitting` key).

## Open (from the draft, not decided here)

Visual angles against real prints · `top` vs. `optical` for print · year
as second title line · weekend emphasis Sunday only or Sat+Sun (today:
`emphasizedWeekdays`, default Sunday) · folio k_w/k_h with real entries ·
recomposition limit 45 % and safe area 80 % with real motifs.
