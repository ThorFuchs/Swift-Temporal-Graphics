# Changelog

Releases are tagged from `VERSION` when a pull request that changes it is
merged (see `.github/workflows/release.yml`).

## 0.6.3 — 2027-01-01

- The package builds with Swift-DiagramKit 0.4, which has a `SceneTile` of its
  own. Drawings and the API stay the same.

## 0.6.2 — 2026-12-28

- The package takes the diagram profile from Swift-Style-Engine 2.0, the new
  name of Swift-Styles. Drawings and the API stay the same. If another package
  still asks for Swift-Styles, that one has to be 1.3.0 or newer. Xcode needs
  to be 27 or newer while both names are in one project.

## 0.6.1 — 2026-12-26

- `astronomy.month-event-agenda` and `astronomy.annual-track-matrix` draw again
  with a long `note`. It stands below the title and wraps when it would leave
  the title no room; 0.6.0 refused such a document.

## 0.6.0 — 2026-12-26

- **Changed look:** `TemporalDiagramEngine` draws calendars, wheels and clocks in
  the refined finish. `scene(for:measurer:finish:)` and `artwork(for:finish:)`
  take `.plain` for the look of 0.5. The `calendar.sheet-*` profiles and the
  themes stay as they are. A document without a `size` is as high as its
  content, and long entries are shortened instead of refused.

## 0.5.0 — 2026-12-26

- `CalendarFinish.refined` draws every calendar, wheel and clock except the
  `calendar.sheet-*` profiles in one quieter look: fine lines and soft fields
  instead of frames, one scale of text sizes, ranges as bands in colours of
  their own, a disc for a chosen day, and rounded hands on the clocks. A page
  without a `size` is as high as its content. Long entries wrap or end in an
  ellipsis with the full text for a screen reader, where the plain look
  refuses them. `RefinedCalendarRenderer` is the same without the `temporal`
  language. `.plain` stays the default and draws as before.
- `DiagramRequest/style` reaches calendars. A document without a `theme` draws
  in the background, ink, line colour, accent and first three palette colours
  of the request, and in its font when Swift-Fonts has the family and the app
  links its pack. Quiet text, soft fills and seasons are mixed from these
  colours. The text size stays with the calendar.
- A `theme` in the document still wins, and requests without a style draw as
  before.
- New: `DesignTokens.styled(_:with:)`, `ThemeStyle`, `ThemeFonts` and
  `SheetTypefaces.standard(for:fonts:)`.
- `TemporalScene.filled(_:theme:)` gives entries, chips and ranges of a tone a
  gradient or a pattern (`SceneFill`, `SceneTile`), as vectors in SVG and PDF. A
  tone keeps its colour where a word on the fill would be harder to read.
- `DiagramRequest/style` sets these fills: a tone takes the gradient or pattern of
  its palette colour, in soft shades. `idPrefix` starts the ids of the
  definitions.
- Swift-Styles is accepted up to 2.0.0, so an app can move to Swift-Styles 1.0
  with this package.

## 0.4.0 — 2026-12-25

- New themes `rounded` and `rounded-midnight`: the diagram profile
  `diagram-rounded-v1` of Swift-Styles, so that calendars and clocks look like
  the charts next to them. White or dark paper, Apple's blue, green and orange,
  8 pt corners and Inter. Every profile and sheet has them; `editorial` and
  `midnight` stay the defaults, and the five older themes draw as before. Fills
  stay flat: a calendar scene has no gradients.
- The rounded themes need `FontPackSans` of Swift-Fonts in the app (about
  18 MB). Without it, drawing fails with a message that names the pack.
- `Theme.accentInk`, `warmInk` and `secondaryInk`: the accents for words, with
  at least 4.5 to 1 on the paper. In the older themes they are the accents.
- `PinnedCoreTextFonts` admits variable faces of the catalogue, with a weight
  after the face ID (`inter/regular@600`).
- Building needs Swift 6.2 or later (Xcode 26), because Swift-Styles brings
  swift-crypto 5.2. With Swift 6.1 the packages do not resolve.
- Code that switches over `ThemeName` or `FontQualificationError` has new cases.
- New dependency: Swift-Styles from 0.2.1 (its tokens only).

## 0.3.1 — 2026-12-24

- Solar catalogue `solar-2001-2050-r2`: the Fagan/Bradley and Lahiri series are
  now computed with Astropy and ERFA from published zero points instead of
  Swiss Ephemeris (AGPL or paid licence). 296 of their 1,204 rows move by one
  minute; two Lahiri entries change their UTC date (14 May 2022, 16 August
  2049). IAU and tropical rows are unchanged, and so is the API.
- `THIRD_PARTY_NOTICES.md` credits the sources of the astronomical data.

## 0.3.0 — 2026-12-24

- Month list and astronomical calendars: `calendar.month-list` (one row for each
  day, one or two columns), `astronomy.annual-track-matrix` (months by up to six
  tracks) and `astronomy.month-event-agenda`. The document supplies every event;
  nothing is computed and no event catalogue is linked. New: `EventTracks`,
  `TrackEvent`, `AstronomicalSign`, and cases of `CivilFigure` and
  `TemporalDiagramSpec.Profile`.
- TG12 civil figures: `CivilFigure` and `CivilFigureRenderer` draw twenty more
  profiles of Catalogue R2: continuous weeks, year and multi-year grids,
  year-day matrix, period strip, grid and panels, week, year and layered year
  wheels, hour grids, day, multi-day and list agendas, timetables, day dial,
  analog, digital and world clocks. The `temporal` language reads all of them;
  existing documents draw as before. `TemporalDiagramSpec.Profile`,
  `TemporalDiagramSpec.Period` and `ComponentRole` have new cases.
- TG10 marks and holidays: `SheetMarks` (holidays with names, 1–3 marks per
  day), `SheetPreset.reserving(marks:legend:)` with a mark row in the
  cells and holiday names below the grid, both inside the solver; year tiles
  colour holidays. In the `temporal` language: `sheet.holidays` (Observance
  R2 presets), `sheet.holidayNames`, and `annotations` on month sheets.
- TG10 month list and flexible sheets: `MonthListLayout`/`MonthListRenderer`
  (one line per day, 1–6 columns, week hairlines), `MonthSheetLayout.resolve`
  for the fallback chain, `SheetPreset.verticalAlignment` (top, optical,
  center), flexible extents (`SheetExtent`: fixed, range, content). In the
  `temporal` language: preset `month-list`, `sheet.fallback`,
  `sheet.verticalAlign`, `sheet.extent`.
- TG10 title over artwork (opt-in, `Band.titleArea` from the catalog's safe
  area and proofed ink), image admission findings (`qualify`: print below
  200 ppi, screen upscaling, crops of 15–45 %), folio entries on top-left
  presets (`reserving(entries:)`, `content` on `calendar.sheet-month`).
- TG11 day and week sheets (draft E2): `SheetDayWeek` (days, week title in
  three forms, ISO week by the Thursday rule, artwork month),
  `DayWeekSheetLayout`/`DayWeekSheetRenderer` with day card, day folio,
  week strip and week grid (7 × 1, 4 + 3 with notes field), measured entries
  (`SheetEntry`), stage 3d (large day number), fallback grid → strip, flexible
  extents. In the `temporal` language: `calendar.sheet-day`,
  `calendar.sheet-week`, `sheet.arrangement`. `CalendarBridge.dayRangeTitle(first:last:template:)`.

## 0.2.0 — 2026-12-21

- TG10 in the `temporal` language: profiles `calendar.sheet-month` and
  `calendar.sheet-year` with a `sheet` object (preset, medium, fitting,
  year layout and columns, emphasized weekdays, decoration zones); refusals
  name the needed stage and the deficit. Examples `sheet-month` and
  `sheet-year`. The engine admits Source Sans 3 next to the pinned Noto faces.
- TG10b: year views: `YearSheetLayout` (one u for twelve tiles, shared title
  size, all titles abbreviated or none, column choice over 1/2/3/4/6 for
  sheets and scrolling screens, `YearSheetReport` with every candidate),
  `YearSheetRenderer` (year title, tiles with band or side artwork or
  placeholders, alternating side images in one column), `YearSheetPreset`
  `.screen`/`.print`; 7 `year-*` specimens.
- TG10c: month artwork in the image zones: `SheetArtwork` (JPEG/PNG header
  check, focal-point cover crop, 45 % recomposition limit), `Primitive.image`
  in SVG and PDF, `GraphicsError.artworkDoesNotFit`, specimens with
  Swift-Illustrations editions (`--illustrations DIR`).
- TG10c: decoration zones for month sheets with month-artwork placeholders:
  `SheetDecoration` (band top/between, side image, marker strip, frame line or
  band, corner zones), stage 3c `SheetReservedArea.decoration`, zone geometry
  in `MonthSheetGeometry`, scene roles `image-zone`, `image-placeholder`,
  `marker-strip`, `sheet-frame`, `corner-ornament`; 11 `deco-*` specimens.
  Undecorated sheets are unchanged.
- TG10a: month sheets on one base unit u (cap height of the day number):
  `SheetMonth`, `SheetPreset`, `SheetLegibility`, `MonthSheetLayout` with
  compensation stages 0–4 and `SheetLayoutReport`, `MonthSheetRenderer`,
  week-number column (Thursday rule), row modes, `temporal-sheet-specimens`.
  `CalendarBridge.weekdaySymbols(form:)`, `monthName(_:abbreviated:)`,
  `CapHeightMeasuring` for `PinnedCoreTextFonts` and `CoreTextMeasurer`.
  Sheets draw with Source Sans 3 from Swift-Fonts (`SheetTypefaces`,
  `PinnedCoreTextFonts.bundled(catalogFaces:)`); direct dependency on Swift-Fonts 0.3.
  Existing profiles unchanged. See `Design/TG10-Month-Year-Sheets.md`.
- Doc comments for the remaining public members of `TemporalDiagrams`
  (`TemporalDiagramSpec`, `TemporalSpecError`, `TemporalDiagramEngine.init`).
  No behaviour change.

## 0.1.0 (2026-12-20)

First release. Engine version `temporal-graphics-0.1.0`.

### Added

- TG04 + TG05 (#1, #2): native temporal foundation, tokenized rendering,
  locked Noto fonts and visual qualification.
- TG06 (#3): typed month facets (multi-month, quarter, half-year, year).
- TG07 (#4): day and week profiles with bounded Gregorian locale presentation.
- TG08 R0 (#5): Gregorian fiscal periods.
- Astronomy R0–R2 (#6–#10): offline astronomical events, convention registry,
  Unicode glyph identities, a static 50-year catalogue, solar ingresses and
  calendar track and agenda candidates.
- Observance R0–R2 (#11, #16, #17, #19): optional holiday presets with
  explicit provenance, a five-year offline edition and an international
  frozen edition.
- Historical R0/R1A (#14, #15): editorial content extraction and the first
  content bank week (design data).
- TG09 (#20, #21): `TemporalDiagrams` registers the language `temporal`
  (`*.temporal.json`, ten profiles) with Swift-DiagramKit; documented in
  [Design/TG09-Diagram-Engine.md](Design/TG09-Diagram-Engine.md).

### Known limits

- Drawing needs CoreText (Apple platforms); on Linux the package builds and
  `render` reports `DiagramError.engine`.
- `DiagramRequest.style` is not applied yet.
