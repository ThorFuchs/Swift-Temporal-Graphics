# TG11 — Day and week sheets

Step 5 of the TG10 plan, after draft **E2** (“Tag und Woche im Gestaltungssystem”,
approved 2026-12-22 with all four proposals). Day and week join the design system of
[TG10](TG10-Month-Year-Sheets.md): the same base unit u (cap height of the day number),
the same tokens, stages, image zones, holidays and marks.

## Decisions (E2, approved)

- **u stays the system unit.** Only the day card enlarges its day number: 5 u, centred,
  like a tear-off calendar. Stage 3d lets it give way to 3.2 u before everything shrinks.
- **Week planner:** print prefers 4 + 3 (Monday–Thursday above Friday–Sunday and a
  notes field), screen prefers 7 × 1. `auto` takes the lowest stage, then that preference.
- **Hour axis** is a later wave (TG11e): it needs its own daylight-saving rules.
- **Desk print** at 0.5 m is a medium like any other: `.print(viewingDistance: 0.5)`
  gives u_ideal ≈ 8.2 pt.

## Views

| View | Arrangements | What it shows |
|---|---|---|
| `day-card` | card | weekday (0.8 u), large number (5 u), month and year (1 u), holiday names, marks; band 3:1/4:1 or side image 1:1 |
| `day-folio` | `beside` (date column ≥ 34 %, hairline, entries) or `stacked` (date above, entries below) | the card without image plus measured entries |
| `week-strip` | `horizontal` (seven fields, label above number, holiday names below) or `vertical` (seven lines, names inline, entries under each day) | title „14.–20. Dezember 2026“ and „KW 51“ |
| `week-grid` | `7x1` or `4+3` with the notes field | fields fill the sheet; header number + weekday, holiday names, entries; writing lines in print |

Entries (`SheetEntry`) are single lines with an optional time in a measured,
right-aligned column („9:30 Zahnarzt“). They are measured by the solver and never
truncated or wrapped: if they do not fit, the stages apply, then the bottleneck.

## Stages

0 field ratio · 1 gaps and margins to their minimum · 3a weekday wide → short → initial ·
3b title „14.–20. Dezember 2026“ → „14.–20. Dez. 2026“ → „14.–20.12.2026“ (card: month
abbreviation) · 3c flatter band, narrower side image · 3d large number 5 u → 3.2 u · 4 all
roles down to u_min · 5 view change, reported only. Stage 3 takes the fewest notches that
reach u_ideal, in the order 3a–3d, and reports the areas it reserved.

## Fallback

`DayWeekSheetLayout.resolve` follows week grid → vertical week strip (with its entries)
on request and returns the grid's bottleneck report. The plain initializer refuses.

## Semantics

- `SheetDayWeek(day:)`, `(weekContaining:)` (display week from the bridge's first
  weekday) and `(isoWeek:)`. The week number shows only when the seven days are exactly
  an ISO week; a Sunday-first week shows none.
- The artwork month is the month of the day, or of the week's Thursday: 28 December
  2026 to 3 January 2027 is week 53 and shows December.
- Flexible extents (`SheetExtent`) work as for months; the search is shared
  (`SheetFlexibleExtent`).

## In the `temporal` language

Profiles `calendar.sheet-day` (period `"2026-12-24"`) and `calendar.sheet-week` (ISO
week or `{"weekContaining": …}`); see [TG09](TG09-Diagram-Engine.md).

## Specimens

`temporal-sheet-specimens` (revision TG10-step5) writes 20 day and week specimens with
Source Sans 3 and Swift-Illustrations artwork; the CI log prints a `STEP5` line per
specimen and the PNG previews.
