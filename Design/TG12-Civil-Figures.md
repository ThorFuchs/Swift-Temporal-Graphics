# TG12 — Long periods, hours, entries, wheels and clocks

Status: implementation candidate. The twenty profiles below complete the native coverage of
Catalogue R2, except for the profiles that TG04–TG08 draw already.

`CivilFigure` names a figure with its period and content, `CivilFigureRenderer` lays it out as
a `TemporalScene`. The `temporal` language reads all of them ([TG09](TG09-Diagram-Engine.md)).
Text, cells and arcs use the existing primitives; an arc is a polygon of one-degree pieces, so
the SVG and PDF exporters did not change.

## Profiles

| Profile | `period` | Own keys |
|---|---|---|
| `calendar.continuous-week-grid` | days | `highlight`, `annotations`, `mutedWeekdays` |
| `calendar.year-week-grid` | `"2026"` | `highlight`, `annotations` |
| `calendar.multi-year` | 2 to 6 years | `highlight`, `annotations` |
| `calendar.year-day-matrix` | `"2026"` | `highlight`, `annotations`, `mutedWeekdays` |
| `calendar.period-strip` | one unit or a range | `highlight`, `annotations`, `mutedWeekdays` |
| `calendar.period-grid` | weeks, months, quarters or years | `highlight`, `annotations` |
| `calendar.period-panels` | as above, up to 12 | `highlight`, `annotations`, `content` (up to 4 lines) |
| `calendar.radial-week` | week | `highlight`, `annotations`, `mutedWeekdays` |
| `calendar.radial-year` | `"2026"` | `highlight`, `annotations`, `angle`: `days` (default) or `equal` |
| `calendar.layered-year-wheel` | `"2026"` | `highlight`, `annotations` |
| `calendar.day-hour-grid` | day or `"nominal"` | `highlight`, `annotations`, `content` (up to 2 lines) |
| `calendar.week-hour-matrix` | week | `highlight`, `annotations`, `content` (1 line), `mutedWeekdays` |
| `calendar.day-agenda` | day or `"nominal"` | `entries`, `hours` |
| `calendar.multi-day-agenda` | 2 to 10 days | `entries`, `hours` |
| `calendar.week-timetable` | week | `entries`, `hours`, `weekdays` |
| `calendar.agenda-list` | day or days | `entries` |
| `clock.day-cycle` | none | `spans` or `marks` |
| `clock.analog`, `clock.digital` | none | `time` |
| `clock.world` | none | `times` (1 to 12) |

All of them take `locale`, `firstWeekday`, `theme`, `size` and `title`, which replaces the title
that follows from the period. A key of another profile is an error.

- **Range:** `{"first": …, "last": …}` in one unit, or a single unit. The format says the unit:
  `2026-12-16`, `2026-W51`, `2026-12`, `2026-Q4`, `2026`.
- **Week:** `"2026-W51"`, `{"weekContaining": "2026-12-16"}` or `"nominal"`, a reference week
  with weekdays and no dates.
- **Highlight:** `{"days": […], "ranges": [[first, last]]}`. Figures of larger units say `units`,
  hour figures say `hours`. Hours are `"09"`, in a week `"monday 09"`; both ends of a range are
  included.
- **Entries:** `{"day", "start", "end", "title", "note", "tone"}`. `day` is a date, in a timetable
  a weekday, and is left out in figures of one day. Times are `HH:mm`; `24:00` ends a day. In an
  agenda list an entry without times lasts the whole day.
- **Hours window:** `["08:00", "18:00"]`; otherwise whole hours around the entries.
- **Dial:** spans are `{"start", "end", "label", "tone"}` and may run through midnight, marks are
  `{"time", "label", "tone"}`.
- **Clock time:** `09`, `09:41`, `09:41:30` or with 3, 6 or 9 further digits.
  World clock places are `{"label", "time", "note"}`.
- `tone` is `accent` (default), `warm` or `secondary`.

## Rules

- Nothing is dropped or shrunk below the smallest type. What does not fit is a parse error.
- Hours are nominal civil hours. A day with a clock change has the same 24 places.
- A clock shows the supplied precision. An hour without minutes is a sector, not a hand, because
  a hand would claim a moment. The world clock converts nothing: every local time is supplied.
- Entries that overlap stand side by side. Their place depends on time and title, never on the
  order in the document. An entry never crosses midnight; it is supplied once for each day.
- The times inside timetable blocks are written in all of them or in none. They are always in the
  accessible label.
- Year panels reserve 54 week columns, so equal weeks stand at equal places in all years.
- Wheels turn clockwise from the top. Month, week and day sectors are proportional to their days,
  unless `angle` is `equal`. ISO weeks at the ends of a year are cut there and keep their number;
  with fewer than four days left there is no room to write it.
- The four quarter colours are the season tokens in calendar order. They say nothing about the
  season of a hemisphere.
- Marks differ in shape as well as colour. The geometry is the same in every theme.

## Evidence

`Tests/TemporalDiagramsTests/TemporalFigureTests.swift` checks places, angles, week numbers, lanes,
precision, refusals and equal geometry across themes. `testExamples` lays out one document for
each profile in [`Examples/Temporal`](../Examples/Temporal), on Apple platforms also as outlined SVG and PDF.
The human design review of Catalogue R2 is open for these profiles as well.
