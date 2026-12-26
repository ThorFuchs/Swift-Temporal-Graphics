# TG12 — Long periods, hours, entries, wheels, clocks, month list and astronomy

Status: implementation candidate. The profiles below complete the native coverage of
Catalogue R2, together with those of TG04–TG08, and add the two astronomical calendars of
[Astro R2](Astro-R2-Visual-Specimens.md).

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
| `calendar.month-list` | `"2026-12"` | `highlight`, `annotations`, `content` (up to 2 lines), `mutedWeekdays` |
| `astronomy.annual-track-matrix` | `"2026"` | `tracks` (1 to 6), `events`, `note` |
| `astronomy.month-event-agenda` | `"2026-12"` | `tracks` (1 to 6), `events`, `note` |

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
- **Tracks and events:** a track is `{"id", "label"}`, an event
  `{"day", "track", "label", "time", "sign"}`. `track` is the id of a track. `time` is text with its
  scale as the source reports it, such as `"14:53 UT"`; only the agenda writes it, the matrix has it in
  the accessible label. `note` is the line below the title: source, date policy, time scale.
- **Sign:** `new-moon`, `first-quarter`, `full-moon`, `last-quarter`, or a zodiac sector from `aries`
  to `pisces` (`scorpio`, `capricorn`). An IAU constellation has no sign; its label carries the
  abbreviation, such as `Oph`.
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
- A month list has two columns from 632 points of inner width, otherwise one. A stronger line ends
  the week.
- An event is drawn on the supplied day. Nothing is computed, converted or checked against an
  ephemeris, and events of one day keep the order of the tracks, because their time scales may differ.
- A track with a sign on every event and more than two events in a month shows signs and day numbers;
  a key below the figure then has the labels. All other tracks write every label.
- The lit part of a moon is the lighter colour in every theme. The halves are those of the northern
  hemisphere.
- Marks differ in shape as well as colour. The geometry is the same in every theme.

## Evidence

`Tests/TemporalDiagramsTests/TemporalFigureTests.swift` checks places, angles, week numbers, lanes,
precision, refusals and equal geometry across themes. `testExamples` lays out one document for
each profile in [`Examples/Temporal`](../Examples/Temporal), on Apple platforms also as outlined SVG and PDF.
The human design review of Catalogue R2 is open for these profiles as well.

## Refined finish

`CalendarFinish.refined` is the look of the `temporal` language for the figures here and for TG04–TG08,
unless the app chooses `.plain`. A document cannot choose. `RefinedCalendarRenderer` lays it out; roles, anchors and spoken
labels are those of the plain look.

- One scale of text sizes for all figures (`Scale` in `RefinedCalendar.swift`).
- Without a requested size the page is as high as its content. With one, rows grow by half at most.
- Rules only between things. A field has a colour or no colour, never a frame.
- A chosen unit is accent with white text, a range a soft band; ranges that touch have different colours.
- Entries have lanes when they overlap. The title comes first, then the time, then the note, as far
  as there is room; the spoken label always has all.
- A word that is wider than its line is divided at the joint of a compound or at a syllable
  (`Hyphenation`), the same on every platform.
- Month and year sheets (TG10, TG11) keep their own design.
