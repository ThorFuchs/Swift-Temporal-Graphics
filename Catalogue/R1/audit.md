# R1 catalogue audit — static temporal graphics

Status: completed design review; implementation and visual qualification not run.

## Audit result

R0: 25 mixed candidate names. R1: 28 projection/layout profiles, 6 bindings and composition recipes, six shared layout kernels, four separately admitted content modes. All 25 historical IDs have explicit dispositions. 11 profiles are core design candidates; 17 are next-wave candidates. Priorities are provisional, not feature promises.

Mode admissions overlap: structure 23, highlight 21, annotation 20, content 10. A mode is not proof of combinability or of a rendered result.

## Changes

- Split Day, Week and Month into compact and spacious forms. Add an editorial month list; keep the linear month as a period-strip variant rather than a separate renderer.
- Expand Year into compact month facets, continuous week grid and month-by-day matrix. Keep multi-year compact and deliberately limited.
- Add coarse period grids and generous period panels for month/quarter/year content. Half-year depends on a declared periodization, not a universal date constructor.
- Add discrete day-hour grid so supplied hour-anchored content need not be an agenda or a time-allocation application.
- Move coverage, activity heatmap, metric and category into explicit binding contracts. Move small multiples and comparison into composition recipes. Host-specific analytical admission is still open; do not assume every profile supports every binding.
- Retain static agendas, timetable, radial year/week, and clocks; time readings require explicit source values and no hidden clock. Avoid Gantt, scheduling, resource/capacity views, timesheets, free/busy or calendar UI.

## Distinct semantics

A date cell, period cell, nominal hour cell, timed entry, and clock reading are different anchors. A clock structure mode still needs a reading; a calendar structure mode can be rendered with no selection. For a day wheel, marks or supplied ranges are required. No theme changes temporal identity. No date picker semantics.

## Design quality gate

Before public API admission, build a visual specimen book: compact and generous specimens with deliberate typography, contrast, whitespace, alignment, annotation collision behavior and print/export readability. Compare identical temporal content under distinct themes and identical themes with different content modes. Qualify semantic fixtures separately from visual fixtures. A layout may be refused if it cannot be rendered faithfully within its declared size.

The [specimen registry](specimens.yaml) contains 18 planned cases, all not-run.

## Remaining decisions

Public Swift names and value adapters; exact calendar/era/rule profiles; first supported time-zone/DST behavior; explicit host compatibility matrix for analytical bindings and combined modes; annotation and content resource types and budgets; text measurement and vector backend contracts; deterministic export limits; test and CI integration. This is not a market-wide reference survey or an implementation qualification.
