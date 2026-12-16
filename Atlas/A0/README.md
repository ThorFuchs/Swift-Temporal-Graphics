# Gold Standard Design Atlas A0

Original static SVG design targets, not production output or accepted visual goldens. One baseline specimen for all 31 R2 profiles plus nine additional design studies. All artwork is original. Gregorian/ISO examples and supplied civil time values only; synthetic content and measurement fixtures are labelled. Font availability and cross-renderer fidelity are not qualified.

## Calendar form and content

### Gregorian calendar · Monday-first

![calendar-month-grid](SVG/calendar-month-grid.svg)

### December 2026 · identical supplied selection

![calendar-month-grid-highlight-editorial](SVG/calendar-month-grid-highlight-editorial.svg)

### December 2026 · one to three supplied symbols

![calendar-month-grid-annotation](SVG/calendar-month-grid-annotation.svg)

### December 2026 · short supplied notes

![calendar-month-folio](SVG/calendar-month-folio.svg)

### Gregorian leap year · 366 civil days

![calendar-year](SVG/calendar-year.svg)

### 2026 · ordinal day columns by month

![calendar-year-day-matrix](SVG/calendar-year-day-matrix.svg)

### 21 December 2026 — 17 January 2027

![calendar-continuous-week-grid](SVG/calendar-continuous-week-grid.svg)

### Seven nominal weekdays × 24 hours · synthetic measurements

![calendar-week-hour-matrix](SVG/calendar-week-hour-matrix.svg)

### Leap year 2024 · 366 angular day units

![calendar-layered-year-wheel](SVG/calendar-layered-year-wheel.svg)

### 2026 · synthetic data · missing is not zero

![calendar-year-week-grid-heatmap](SVG/calendar-year-week-grid-heatmap.svg)

## Theme comparison

Identical December 2026 selection and geometry, five token themes.

![editorial](SVG/calendar-month-grid-highlight-editorial.svg)

![modernist](SVG/calendar-month-grid-highlight-modernist.svg)

![botanical](SVG/calendar-month-grid-highlight-botanical.svg)

![midnight](SVG/calendar-month-grid-highlight-midnight.svg)

![monochrome](SVG/calendar-month-grid-highlight-monochrome.svg)

## Full index

| Profile | Mode | Theme | SVG |
|---|---|---|---|
| calendar.day-card | structure | editorial | [calendar-day-card](SVG/calendar-day-card.svg) |
| calendar.day-folio | content | editorial | [calendar-day-folio](SVG/calendar-day-folio.svg) |
| calendar.week-strip | highlight | editorial | [calendar-week-strip](SVG/calendar-week-strip.svg) |
| calendar.week-grid | content | editorial | [calendar-week-grid](SVG/calendar-week-grid.svg) |
| calendar.month-grid | structure | editorial | [calendar-month-grid](SVG/calendar-month-grid.svg) |
| calendar.month-folio | content | editorial | [calendar-month-folio](SVG/calendar-month-folio.svg) |
| calendar.month-list | content | editorial | [calendar-month-list](SVG/calendar-month-list.svg) |
| calendar.multi-month | structure | editorial | [calendar-multi-month](SVG/calendar-multi-month.svg) |
| calendar.quarter | structure | editorial | [calendar-quarter](SVG/calendar-quarter.svg) |
| calendar.half-year | structure | editorial | [calendar-half-year](SVG/calendar-half-year.svg) |
| calendar.year | structure | editorial | [calendar-year](SVG/calendar-year.svg) |
| calendar.year-day-matrix | highlight | editorial | [calendar-year-day-matrix](SVG/calendar-year-day-matrix.svg) |
| calendar.year-week-grid | highlight | editorial | [calendar-year-week-grid](SVG/calendar-year-week-grid.svg) |
| calendar.multi-year | structure | editorial | [calendar-multi-year](SVG/calendar-multi-year.svg) |
| calendar.period-strip | highlight | editorial | [calendar-period-strip](SVG/calendar-period-strip.svg) |
| calendar.period-grid | structure | editorial | [calendar-period-grid](SVG/calendar-period-grid.svg) |
| calendar.period-panels | content | editorial | [calendar-period-panels](SVG/calendar-period-panels.svg) |
| calendar.radial-year | structure | editorial | [calendar-radial-year](SVG/calendar-radial-year.svg) |
| calendar.radial-week | structure | editorial | [calendar-radial-week](SVG/calendar-radial-week.svg) |
| calendar.day-hour-grid | annotation | editorial | [calendar-day-hour-grid](SVG/calendar-day-hour-grid.svg) |
| calendar.day-agenda | content | editorial | [calendar-day-agenda](SVG/calendar-day-agenda.svg) |
| calendar.week-timetable | content | editorial | [calendar-week-timetable](SVG/calendar-week-timetable.svg) |
| calendar.multi-day-agenda | content | editorial | [calendar-multi-day-agenda](SVG/calendar-multi-day-agenda.svg) |
| calendar.agenda-list | content | editorial | [calendar-agenda-list](SVG/calendar-agenda-list.svg) |
| clock.day-cycle | highlight | editorial | [clock-day-cycle](SVG/clock-day-cycle.svg) |
| clock.analog | structure | editorial | [clock-analog](SVG/clock-analog.svg) |
| clock.digital | structure | editorial | [clock-digital](SVG/clock-digital.svg) |
| clock.world | structure | editorial | [clock-world](SVG/clock-world.svg) |
| calendar.continuous-week-grid | highlight | editorial | [calendar-continuous-week-grid](SVG/calendar-continuous-week-grid.svg) |
| calendar.week-hour-matrix | structure | editorial | [calendar-week-hour-matrix](SVG/calendar-week-hour-matrix.svg) |
| calendar.layered-year-wheel | structure | editorial | [calendar-layered-year-wheel](SVG/calendar-layered-year-wheel.svg) |
| calendar.month-grid | highlight | editorial | [calendar-month-grid-highlight-editorial](SVG/calendar-month-grid-highlight-editorial.svg) |
| calendar.month-grid | highlight | modernist | [calendar-month-grid-highlight-modernist](SVG/calendar-month-grid-highlight-modernist.svg) |
| calendar.month-grid | highlight | botanical | [calendar-month-grid-highlight-botanical](SVG/calendar-month-grid-highlight-botanical.svg) |
| calendar.month-grid | highlight | midnight | [calendar-month-grid-highlight-midnight](SVG/calendar-month-grid-highlight-midnight.svg) |
| calendar.month-grid | highlight | monochrome | [calendar-month-grid-highlight-monochrome](SVG/calendar-month-grid-highlight-monochrome.svg) |
| calendar.month-grid | annotation | editorial | [calendar-month-grid-annotation](SVG/calendar-month-grid-annotation.svg) |
| calendar.year-week-grid | structure | monochrome | [calendar-year-week-grid-heatmap](SVG/calendar-year-week-grid-heatmap.svg) |
| clock.analog | structure | editorial | [clock-analog-hour](SVG/clock-analog-hour.svg) |
| clock.analog | structure | editorial | [clock-analog-minute](SVG/clock-analog-minute.svg) |

[Manifest](manifest.json) · [Tokens](../../Design/Tokens/atlas-tokens.json) · [Elements](../../Design/Elements/elements.yaml) · [Design contract](../../Design/Atlas-Quality.md)

Regenerate with `node Atlas/A0/generate.mjs`; compare retained SVGs with `node Atlas/A0/generate.mjs --check`. The generator is deliberately a small design-reference program, not production code. It uses UTC calendar arithmetic only for fixed Gregorian specimens; the Swift implementation must use its own qualified calendar adapters.
