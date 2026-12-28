# Swift Temporal Graphics

Native Swift temporal visualization for documents, publications and presentations.

**Display only.** Render calendar structure, supplied temporal selections, annotations and explicitly admitted cell content. No calendar UI controls, editing, interaction, scheduling, capacity planning, timesheets or Gantt charts.

## Design baseline

- [Scope and design principles](Design/Scope.md)
- [Architecture](Design/Architecture.md)
- [Content and layout contracts](Design/Content-and-Layout.md)
- [Catalogue R0](Catalogue/R0/profiles.yaml) — historical 25-profile proposal
- [Catalogue R1](Catalogue/R1/profiles.yaml) — audited 28 geometry profiles
- [R1 bindings and recipes](Catalogue/R1/bindings.yaml)
- [R0 to R1 crosswalk](Catalogue/R1/migration.yaml)
- [R1 audit](Catalogue/R1/audit.md)
- [Catalogue R2](Catalogue/R2/profiles.yaml) — 31 profiles, final design review candidate
- [R2 bindings](Catalogue/R2/bindings.yaml) · [compatibility](Catalogue/R2/compatibility.yaml) · [migration](Catalogue/R2/migration.yaml)
- [R2 research audit](Catalogue/R2/audit.md)
- [Planned qualification specimens](Catalogue/R2/specimens.yaml)

## Gold Standard Design Atlas

- [A0 visual reference gallery](Atlas/A0/README.md) — 40 original SVG specimens covering 31 profiles
- [Design tokens](Design/Tokens/atlas-tokens.json) — five themes; `rounded` and `rounded-midnight` come from the diagram profile of Swift-Style-Engine and need the product `FontPackSans` of Swift-Fonts in the app
- [Element catalogue](Design/Elements/elements.yaml) — 31 reusable elements
- [Design quality contract](Design/Atlas-Quality.md)

## Native implementation candidate (TG04)

- [Native foundation, boundaries and qualification](Design/TG04-Native-Foundation.md)
- SwiftPM targets: TemporalCore, TemporalFoundation, TemporalDesign, TemporalGraphics, TemporalSVG.
- First bounded native vertical slice: month-grid and month-folio, with the original A0 tokens.
- Run `swift test` and `swift test -c release` with Swift 6.2 or later. No qualified render goldens or released API are claimed.


## Native visual candidate (TG05)

- [Font lock, visual matrix and qualification contract](Design/TG05-Native-Visual-Qualification.md)
- Run `swift run -c release temporal-specimens /path/to/empty/output` on macOS to generate actual locked-font outlined SVG specimens. The CI retains native render and raster/PDF review artifacts; no accepted visual goldens are implied.

## Native month-facet candidate (TG06)

- [TG05 reviewed F0 regression reference](Qualification/TG05/Reference-review.md) — 40 retained PNGs and a screen PDF proof.
- [TG06 month-facet implementation contract](Design/TG06-Month-Facets.md) — native multi-month, quarter, Gregorian half-year and year profiles.
- Run `swift run -c release temporal-facet-specimens /path/to/empty/output` on macOS for the 63-specimen candidate matrix.

## Native day/week candidate (TG07)

- [TG07 day/week and Gregorian localization contract](Design/TG07-Day-Week.md). Four day/week profiles, four bounded locale candidates; ISO week and display week remain separate.
- Run `swift run -c release temporal-day-week-specimens /path/to/empty/output` on macOS for the 91-specimen candidate matrix.
- TG08: explicitly configured Gregorian fiscal periodization; RTL and other calendar systems deferred.

## Calendars in Swift-DiagramKit (TG09)

- [TG09 diagram engine contract](Design/TG09-Diagram-Engine.md). Product `TemporalDiagrams`: language `temporal`, fence `temporal`, files `*.temporal.json`, ten profiles of TG04–TG08 including fiscal periods, plus the TG10 sheets `calendar.sheet-month` and `calendar.sheet-year`.
- [TG12 civil figures](Design/TG12-Civil-Figures.md). Twenty-three profiles for long periods, hours, entries, wheels, clocks, the month list and astronomical calendars: `CivilFigure` in `TemporalGraphics`, and in the `temporal` language.
- `try DiagramRegistry(TemporalDiagramEngine.registrations)`; examples in [Examples/Temporal](Examples/Temporal). Outlined SVG and PDF with the pinned fonts on Apple platforms.

## Releases

The version is in [VERSION](VERSION). Merging a pull request that changes it lets the Release workflow create the tag and the GitHub release. Depend on the package with `from: "0.6.2"`. Release history: [CHANGELOG.md](CHANGELOG.md).
