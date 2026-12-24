# TG09 — Calendars as a Swift-DiagramKit engine

Status: implementation candidate on TG04–TG08, TG10, TG11 and TG12.

The target `TemporalDiagrams` makes the native calendar profiles available to
Swift-DiagramKit, and through it to Swift-Diagram-Engine, under one diagram language:

| Language | Fence | Files | Source |
|---|---|---|---|
| `temporal` | `temporal` | `*.temporal.json` | one calendar document (JSON) |

```swift
import DiagramKit
import TemporalDiagrams

let registry = try DiagramRegistry(TemporalDiagramEngine.registrations)
let source = #"{"profile": "calendar.month-grid", "period": "2026-12"}"#
let artwork = try await registry.render(DiagramRequest(language: .temporal, source: source))
```

## Document

A document names exactly one admitted geometry profile and its period. Unknown keys are
rejected with their JSON pointer, so a typo never draws another calendar silently.
`$schema` and `description` are accepted and ignored.

| Key | Required | Value |
|---|---|---|
| `profile` | yes | one of the profiles below or of [TG12](TG12-Civil-Figures.md) |
| `period` | yes | depends on the profile, see below |
| `locale` | no | `en_US` (default), `en_GB`, `de_DE`, `fr_FR` (the TG07 locale candidates) |
| `firstWeekday` | no | `monday` … `sunday`; default from the locale |
| `theme` | no | `editorial`, `modernist`, `botanical`, `midnight`, `monochrome`; default follows the request appearance (light `editorial`, dark `midnight`) |
| `mutedWeekdays` | no | weekdays drawn muted; default `["saturday", "sunday"]` |
| `orientation` | no | `horizontal` (default) or `vertical`; `calendar.week-strip` only |
| `size` | no | `{"width": …, "height": …}` in points, 0 < value ≤ 16384 |
| `highlight` | no | `{"days": ["YYYY-MM-DD", …], "ranges": [["first", "last"], …]}` |
| `annotations` | no | `{"YYYY-MM-DD": ["accent" \| "warm" \| "secondary", …]}`, 1 to 3 marks |
| `content` | no | `{"YYYY-MM-DD": ["line", …]}`; month folio and week grid 1–2 lines, day folio 1–3, `calendar.sheet-day` 1–12, `calendar.sheet-week` 1–6; on day and week sheets a leading `9:30 ` is the time |
| `sheet` | no | TG10/TG11 sheet options; the four `calendar.sheet-*` profiles only (see below) |

`highlight`, `annotations` and `content` exclude each other (the TG05 content modes).
Every date must lie inside the drawn calendar.

| Profile | `period` |
|---|---|
| `calendar.month-grid`, `calendar.month-folio` | `"2026-12"` |
| `calendar.multi-month` | `{"first": "2026-11", "last": "2027-02"}` (2–12 months) |
| `calendar.quarter` | `"2026-Q4"` or a fiscal period with `"quarter": 1…4` |
| `calendar.half-year` | `"2026-H2"` or a fiscal period with `"half": 1…2` |
| `calendar.year` | `"2026"` or a fiscal period |
| `calendar.day-card`, `calendar.day-folio` | `"2026-12-16"` |
| `calendar.week-strip`, `calendar.week-grid` | ISO week `"2026-W51"`, or display week `{"weekContaining": "2026-12-16"}` |
| `calendar.sheet-month` | `"2027-03"` |
| `calendar.sheet-year` | `"2027"` |
| `calendar.sheet-day` | `"2026-12-24"` |
| `calendar.sheet-week` | ISO week `"2026-W51"`, or display week `{"weekContaining": "2026-12-16"}` |

The twenty-three TG12 profiles, from `calendar.continuous-week-grid` to `astronomy.month-event-agenda`, have their own
periods and keys, listed in [TG12](TG12-Civil-Figures.md#profiles).

A fiscal period (TG08) is `{"startMonth": 4, "fiscalYear": 2027, "naming": "endYear"}`;
`fiscalYear` is the label year under `naming` (`endYear` by default, or `startYear`).

Examples: [`Examples/Temporal`](../Examples/Temporal).

### TG10 sheets

`calendar.sheet-month` and `calendar.sheet-year` draw the design system of
[TG10](TG10-Month-Year-Sheets.md): one base unit u (cap height of the day number), Source Sans 3
from Swift-Fonts, compensation stages 1–4 by default, image zones with placeholders in the
month's tone. Every key of `sheet` is optional:

| Key | Value |
|---|---|
| `preset` | month: `month-compact` (default), `month-generous`, `wall-print`, `month-list` (one line per day, 1–6 columns); year: `year-screen` (default), `year-print`; day: `day-card` (default), `day-folio`; week: `week-grid` (default), `week-strip` |
| `arrangement` | day and week only: `auto` (default); folio `beside`/`stacked`, strip `horizontal`/`vertical`, grid `7x1`/`4+3` |
| `medium` | `"screen"` (default) or `{"print": metres}` (0.2–10); print presets default to 1.5 m (wall) and 0.75 m (year) |
| `fitting` | `"standard"` (stages 1–4, default), `"refuse"`, or `{"maxStage": 0…4}` |
| `layout` | year only: `"sheet"` (default; width and height given) or `"scroll"` (height follows from the tiles) |
| `columns` | year only: admitted column counts, distinct values of 1, 2, 3, 4, 6 |
| `emphasizedWeekdays` | weekdays whose numbers are drawn warm; default `["sunday"]` (replaces `mutedWeekdays`) |
| `holidays` | a holiday preset of Observance R2 (2024–2028): `de-national`, `de-by-statewide`, `gb-england-wales`, `gb-scotland`, `gb-northern-ireland`, `fr-national`, `us-federal-regular`, `at-national`, `ch-federal-only`, `ch-zh-cantonwide`, `it-national`, `se-national`, `no-national`, `dk-national`, `fi-national`; rule projections are admitted |
| `holidayNames` | month sheets: list the names below the grid (default `true`) |
| `fallback` | month and week: `"none"` (default; a sheet that does not fit is an error) or `"chain"` (month: generous → compact → month list; week: grid → vertical strip) |
| `verticalAlign` | month, day and week: `"top"` (default), `"optical"` (40 : 60) or `"center"` for the height left over |
| `extent` | month, day and week, replaces `size`: `{"width": …, "height": …}`, each a number, `[minimum, ideal, maximum]` or `"content"` (missing = content; at most one axis follows the content) |
| `decoration` | `{"band": {"ratio": "3:1"…"7:1", "anchor": "top"\|"between", "density": "dense"\|"airy"}, "side": {"ratio": "1:1"\|"3:4"\|"2:3", "edge": "left"\|"right"}, "marker": {"edge": …}, "frame": {"style": "line"\|"band", "corners": ["tl", "tr", "bl", "br"]}}` |

A month sheet admits `highlight`, `annotations` (1–3 marks per day; the cells reserve a mark row) or, with `month-generous` or `wall-print`, `content` (folio entries, 1–2 lines a day, measured into the cells); a year view takes holidays only. A sheet that does
not fit at a legible size within the admitted stages is a parse error that names the stage it
would need, the binding axis and its deficit, and the next preset where there is one. Month
artwork is supplied by hosts through `MonthSheetRenderer` / `YearSheetRenderer`, never by the
document. Default sizes: month sheet 420 × 440 (with image zones 420 × 560), generous 720 × 480,
wall print A4; year view 900 × 1200, year print A3 portrait, scroll 375 wide.

`calendar.sheet-day` and `calendar.sheet-week` draw [TG11](TG11-Day-Week-Sheets.md) (draft E2):
day card (large number 5 u), day folio with entries, week strip and week grid (7 × 1 on
screen, 4 + 3 with a notes field in print). They take `annotations` (marks), `holidays` and
`content` (day: `day-folio` only; week: not on a horizontal strip), no `highlight`. A week
band may be 3:1 to 7:1 and shows the artwork of the week's Thursday month; only the day card
takes a side image. Default sizes: card 360 × 360, folio 720 × 360 (stacked 375 × 600),
strip 720 × 220 (vertical 375 × 720), grid 1200 × 560, in print A5 landscape.

## Size

The document's `size` wins, then `DiagramRequest.chartSize`, then the reviewed specimen size
of the profile: month grid 800 × 480 (6 week rows 800 × 560), month folio 800 × (180 + 82 per
week row), facets 900 wide and 410/680/940/1200 high for 1–4 facet rows, day card 480 × 440,
day folio 960 × 420, week strip 1100 × 420 (vertical 650 × 1350), week grid 1240 × 470.
A size the layout cannot honour is a parse error ("the size is too small …"), never a shrink.

## Output

- SVG: `PinnedCoreTextFonts.renderOutlined`, the same TG05 export as the specimens: text as
  glyph outlines of the pinned Noto faces, `data-role`, `data-date` and `aria-label` kept.
- PDF: `PinnedCoreTextFonts.renderPDF`, one page at the scene size, drawn from the same scene
  and the same glyph outlines. No installed fonts.
- `engineVersion` `temporal-graphics-0.3.0`; it changes whenever artwork for an equal request
  can change.
- Errors: every rejection that depends on the request alone is `DiagramError.parse` with the
  JSON pointer, and is cached. Missing fonts or tokens are `DiagramError.engine`.

## Boundaries

- Drawing needs CoreText (Apple platforms). On Linux the target builds,
  `TemporalDiagramEngine.scene(for:measurer:)` lays calendars out with any `TextMeasurer`, and
  `render` reports `DiagramError.engine`.
- `DiagramRequest.style` (DiagramKit 0.3.1) is not applied yet: calendars keep the A0 theme
  tokens until the diagram roles of DesignTokens #5 exist. `idPrefix` is validated; the SVG has
  no IDs.
- The astronomical profiles draw supplied events. The event catalogues of `TemporalAstronomy`
  stay outside the engine, so their resources never travel with it; the public redistribution
  review of the solar catalogue ([Astro R1C](Astro-R1C-Solar-Ingress.md)) is still open.
- Historical content stays outside the language for now.
