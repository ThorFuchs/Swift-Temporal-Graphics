# TG09 — Calendars as a Swift-DiagramKit engine

Status: implementation candidate on TG04–TG08. No new geometry, tokens or profiles.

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
| `profile` | yes | one of the ten profiles below |
| `period` | yes | depends on the profile, see below |
| `locale` | no | `en_US` (default), `en_GB`, `de_DE`, `fr_FR` (the TG07 locale candidates) |
| `firstWeekday` | no | `monday` … `sunday`; default from the locale |
| `theme` | no | `editorial`, `modernist`, `botanical`, `midnight`, `monochrome`; default follows the request appearance (light `editorial`, dark `midnight`) |
| `mutedWeekdays` | no | weekdays drawn muted; default `["saturday", "sunday"]` |
| `orientation` | no | `horizontal` (default) or `vertical`; `calendar.week-strip` only |
| `size` | no | `{"width": …, "height": …}` in points, 0 < value ≤ 16384 |
| `highlight` | no | `{"days": ["YYYY-MM-DD", …], "ranges": [["first", "last"], …]}` |
| `annotations` | no | `{"YYYY-MM-DD": ["accent" \| "warm" \| "secondary", …]}`, 1 to 3 marks |
| `content` | no | `{"YYYY-MM-DD": ["line", …]}`; month folio and week grid 1–2 lines, day folio 1–3 |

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

A fiscal period (TG08) is `{"startMonth": 4, "fiscalYear": 2027, "naming": "endYear"}`;
`fiscalYear` is the label year under `naming` (`endYear` by default, or `startYear`).

Examples: [`Examples/Temporal`](../Examples/Temporal).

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
- `engineVersion` `temporal-graphics-0.1.0`; it changes whenever artwork for an equal request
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
- Astro tracks, observance presets and historical content stay outside the language for now.
  They are separate workstreams with their own qualification.
