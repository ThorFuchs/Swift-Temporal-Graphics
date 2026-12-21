# TG10 — Design system for month and year sheets

Status: workstream. Waves TG10a, TG10b and TG10c implemented, TG10d planned.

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
| Month artwork (TG10c) | **Placeholders first** (Thorsten, 21 Dec 2026): every image zone is drawn as a labelled placeholder in its target ratio; the real month graphics are loaded later into the same slots. |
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

**TG10b — year views (implemented).** `YearSheetLayout` / `YearSheetRenderer`
with `YearSheetPreset` (`.screen`, `.print` with a 10 mm margin floor). A tile
is a month with margin 0 (`yearTile`, `fixed6`), solved by the month solver at
one u shared by all twelve tiles: identical tile size, cell size and title
size; the widest month title binds, and all twelve titles are abbreviated or
none. Year title 3.6 u + gap 2.4 u, margin 2.4 u, tile gap G = 2.6 u
(≥ 3·max g). Compensation stages 1–4 act on all tiles together and are
reported once (`YearSheetReport.tile`).

Column choice over {1,2,3,4,6} (§10.2), every candidate in the report with
u* without and with compensation:
- sheet (W and H given): among the counts that reach u_ideal with the
  admitted stages, the largest u* without compensation; otherwise the largest
  compensated u*. Ties within 1 % go to the count that leaves the least
  height unused (within 2 % of H), then to more columns.
- scroll (height free): the most columns that reach u_ideal; u = u_ideal and
  the height follows from the natural tile height.
On a sheet the remaining height widens the row gaps up to 3 G; the rest stays
below. Each tile keeps its decoration slot (band or side image) with month
artwork (`artwork: [monthNumber: SheetArtwork]`) or a placeholder; one column
with side images alternates the side from tile to tile. Tile titles are
`facet-title`, the year is the `period-title`.

Results with the fixture metrics: 600 × 800 → 3 × 4 at u 9.45 (draft: 9.45);
A3 portrait, 4:1 bands, print at 0.75 m → 3 × 4 at u_ideal 12.2 (stage 2);
A3 landscape, 3:1 bands → 4 × 3 at u 11.1 (stage 4, reduced; 6 × 2 reaches
11.2 but leaves a third of the height empty); tablet
1024 × 1366 with 1:1 side images → 2 × 6 (u_max 11); 375 scroll → 2 × 6;
390 scroll with 2:3 side images → 1 × 12. Specimens `year-*` (A3 also PDF),
with Swift-Illustrations editions where the 3:1 headers fit; 1:1 and 2:3 side
images stay placeholders until portrait variants exist (Swift-Illustrations
issue 6). Open: a frame around the whole year sheet, weekday reserve for mixed
visibility (§8.3), neutral 14 % tone for a missing image instead of the
placeholder.

**Marks and holidays (implemented, build plan step 3).** E1 left the marker
reserve open (§12); this is our own rule set. `SheetMarks` carries holidays
(observed day → names) and marks (day → 1–3 `AnnotationMark`s).
- Holidays draw the day number in the emphasis colour (like Sunday) with
  "6. Mai: Christi Himmelfahrt" as accessible name. Month sheets list the
  names below the reference grid ("6 Christi Himmelfahrt", 0.62 u, muted,
  line height 1.75 × cap, gap 1.0 u, wrapped at the block width). The solver
  measures the entries (`SheetPreset.legendEntries`, from
  `SheetMarks.legendEntries(in:)`) and reserves the lines they wrap to at the
  narrowest block it can place. Year tiles colour the numbers only.
- Marks need `markReserve` (0.75 u, `preset.reserving(marks: true)`): the
  cell height need grows by the reserve, the number and the mark row are
  centred as one stack, and marks are distinct shapes (dot, diamond, cross,
  0.4 u) as in TG05. Marks without a reserve, outside the month or more than
  three per day are refused.
- Both reserves enter the solver, so the report and the column choice of a
  year view see them.
Holiday data comes from Observance R2 (2024–2028, 15 presets); the
specimens and the `temporal` language admit rule projections. Specimens
`marks-*` (de May with band, gb December with substitute days, fr May) and `year-a3-holidays-de-by`.

**TG10c — decoration zones (implemented, placeholders).** `SheetDecoration`
on `SheetPreset` (`preset.decorated(_:)`): band top or between (ratio chain
3:1 → 4:1 → 5:1 → 7:1, max share 50 %, print 42 %), side image left or right
(1:1, 3:4, 2:3; 40 % of the content width, 22 % in stage 3c, gap 1.6 u),
marker strip (0.7 u, gap 0.9 u), frame as line (0.10 u, ≥ 0.75 pt) or painted
band (0.9 u) with inner clearance 1.5 u, corner zones q = 4.2 u with grow-in;
the title zone ends 0.6 u before a top corner, two top corners centre the
title, bottom corners add q/2 + 0.3 u below the grid. Stage 3c
(`SheetReservedArea.decoration`, only for presets with band or side image)
flattens the band until it takes ≤ 85 % of its share and narrows the side
image; it is in the report and its trace. The frame hugs the block, as in the
draft prototype. `MonthSheetGeometry` exposes `band`, `side`, `marker`,
`frame` and `titleCentred`.

Rendering: each image zone is one `image-zone` element anchored to the month
(`data-month` in SVG) with the accessible name „Monatsgrafik Dezember 2026
(Platzhalter 3:1)“ (de/en/fr/pl). Placeholders use the prototype's month hue
(12 colours), tinted towards the theme paper (so dark themes stay dark),
deterministic soft motifs (dense: mass at the sides; airy: quiet middle), a
thin outline and a visible label chip. Marker strip, frame band and corner
ornaments (paper disc, three quarter arcs) use the same hue. Specimens: 11
`deco-*` cases incl. the A3 wall print with the 3:1 band (also PDF).

Month artwork: `SheetArtwork` (JPEG or PNG bytes, pixel size and type read
from the header, focal point, editorial title, source identity) passed to
`MonthSheetRenderer.scene(…, artwork: [.band: art])` replaces the placeholder
of that zone. The scene carries it as `Primitive.image` with a cover crop around
the focal point; SVG embeds it as a data URI in a nested viewport, the PDF
draws it with CoreGraphics. A crop that would discard more than 45 % of the
picture (recomposition limit) throws `GraphicsError.artworkDoesNotFit`, so a
3:1 banner fills a 3:1 or 4:1 band but never a 1:1 side image. The engine does
not depend on an illustration library: hosts resolve the picture. The
specimens read Swift-Illustrations (16 seasonal editions, 3:1 headers) from a
checkout with `--illustrations DIR`, verify each delivery file against the
catalog's SHA-256, and render nine `art-*` cases; CI pins the checkout.

Open in TG10c: safe areas from the illustration catalog (title over artwork,
opt-in only), §9.3 admission rules as report warnings, missing image in year views
(neutral tone 14 %), marker reserve for annotation mode.

**Month list, vertical alignment, flexible mode (implemented, build plan
step 4).** E1 sketches the list only as the end of the fallback chain
(§3.6, §5); the rules here are ours.
- `MonthListLayout` / `MonthListRenderer`: one line per day, „12 MI“, the
  number right-aligned in the widest number, the short weekday at 0.62 u
  (floor as the weekday labels), pitch 1.9 u (min 1.5), 0.7 u extra and a
  hairline before each week, 1–6 balanced columns, title 1.6 u (min 1.2,
  then the CLDR abbreviation). Column choice: the fewest columns that reach
  u_ideal at stage 0 (a list reads down; a strip becomes one column);
  otherwise the largest u within 1 %, then the lowest stage, then fewer
  columns. Holidays draw warm, their names stand inline where the column has
  room (always in the accessible name); marks need `markReserve`.
- `MonthSheetLayout.resolve(…)` follows the suggestions (generous → compact →
  `month-list`) and returns `.list(layout, bottleneck:)` with the first
  report. It is the caller's explicit choice; the plain initializer still
  refuses (Thorsten's rule: stage 5 is never silent). When even the list does
  not fit, the first report is thrown.
- `SheetPreset.verticalAlignment`: `top` (default; the rest below is the free
  zone), `optical` (40 % above, 60 % below) or `center`. With `natural6` the
  missing rows stay inside the block, so series still align.
- Flexible mode (§3.4): `MonthSheetLayout(…, width: SheetExtent, height:
  SheetExtent)` with `.fixed`, `.range(minimum:ideal:maximum:)` and
  `.content`. One axis given: it grows within its range until u_ideal holds
  at stage 0; the other axis is the smallest extent that keeps the stage and
  u of the open sheet (the ideal cell height). Two ranges: a shortfall grows
  the binding axis (from the refusal report; title counts as width) up to
  its maximum, then the other; a surplus shrinks width, then height, towards
  the minimum while u stays at u_max.
Specimens `list-bottleneck-164`, `list-strip-may-de`, `flex-width-375-band`,
`flex-range-grow`, `valign-top-360x560`, `valign-optical-360x560`.

**Title over artwork, image admission, folio entries (implemented, build
plan step 4).**
- Title in the picture is opt-in: `SheetDecoration.Band.titleArea` from
  `SheetArtwork.titleArea`, whose `SheetSafeArea` comes from the
  illustration catalog (`placement.safeAreas`, role `title`, with the
  proofed ink). The solver maps the calm area through the cover crop of the
  band's ratio (dropped when the crop cuts more than a tenth of it), sets
  name over year (year at 0.55 of the cap, 2.05 caps tall), centred, at most
  the ideal title size and at least its minimum, with 8 % side room. The
  title row is then free for the grid. The full name comes first; the
  abbreviation only once stage 3b admits it. It is taken only when it costs no
  compensation stage against the row title and keeps u at u_ideal or the
  row's u; otherwise the title stays in its row. `report.titleInArtwork`
  says which. Top bands only.
- Image admission (§9.3) as findings: `MonthSheetLayout.qualify(artwork:
  medium:screenScale:)` returns `SheetArtworkWarning`s: print below 200 ppi
  in the zone, screen below `screenScale` picture pixels per point, and
  crops of 15–45 % (beyond 45 % is refused as before). The specimens print
  them (`QUALIFY`).
- Folio entries (E1 §12 leaves k_w/k_h open; our rule): `SheetPreset.
  reserving(entries:)` for top-left presets (generous, wall print), 1–2 lines
  a day at 0.62 u (week-number floor), pitch 1.5 cap, 0.45 u below number and
  marks. The solver measures the widest line into the cell width and the
  lines into the cell height, so a long entry compensates or refuses and is
  never clipped. Centred presets, the list and more lines than reserved are
  refused. In the `temporal` language: `content` on `calendar.sheet-month`
  with `month-generous` or `wall-print`.
Specimens `title-wall-a3-dec-botanical` (also PDF), `title-compact-jan-alpine`,
`title-generous-mar-fuji`, `folio-generous-mar-de`.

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
