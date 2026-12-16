# TG03 — R2 final catalogue review

Status: design closure candidate, not an implementation or conformance claim.

R1's 28 profiles and six bindings/recipes remain traceable. R2 adds three layout profiles and two composition recipes; total 31 profiles, eight bindings/recipes, unchanged six kernels. No new UI or scheduling capability is admitted. See the migration and proposed compatibility allowlist.

## Public reference sweep (2026-12-16)

| Reference | Finding and disposition |
|---|---|
| [D3 Calendar](https://observablehq.com/@d3/calendar) and [Observable Plot Calendar](https://observablehq.com/@observablehq/plot-calendar) | Continuous weekday grid, month boundaries, weekday inclusion and separate value encoding. Generalize the year week-grid to arbitrary finite extents. Year Week Grid remains a year-specialized preset of the same kernel. |
| [Wang, Cook, Hyndman 2020](https://fpp.robjhyndman.com/publications/calendar-vis/) and [sugrrants vignette](https://cran.csail.mit.edu/web/packages/sugrrants/vignettes/frame-calendar.html) | Independent cell graphics and faceting. Already covered by Small Multiples; no proliferation of per-glyph profiles. |
| [EU Data Visualisation Guide: Calendar heatmap](https://data.europa.eu/apps/data-visualisation-guide/calendar-heatmap) | Hourly calendar data and marginal summaries. Admit Week Hour Matrix and Margin Summaries recipe; never infer allocations or elapsed-hour geometry. |
| [Tsspiral hierarchical plot](https://thiyangt.github.io/tsspiral/reference/temporal_hierarchical.html) | Shared angular coordinates across resolutions. Admit Layered Year Wheel as constrained nested calendar geometry; distinct from multi-year spiral. |
| [D3 spiral heatmap](https://github.com/tomshanley/d3-spiral-heatmap) | Continuous spiral encodes progression and recurrence; defer pending semantic/leap-day and visual reading tests. |
| [Hebcal custom calendar](https://www.hebcal.com/hebcal/) | Alternative calendar as primary structure or secondary day label. Admit Dual Calendar Labels recipe; no external conversion or holiday service inside rendering. |
| [Printable calendar creator](https://www.timeanddate.com/calendar/basic.html) | Day/week/month/year and multi-month print forms, already covered. Landscape/portrait and size are variants, not new semantic profiles. |

## Other dispositions

Fiscal years, academic years, week-number display, alternate calendars, date-range posters, season labels, and typography variations are explicit context/periodization, label policies or styles. They do not warrant duplicating profile IDs. Moon phases, sunrise/sunset and religious observance marks may be supplied annotations or content; no ephemeris, geography inference or holiday provider. Pure time-series, Gantt, interactive components, availability and time tracking stay outside scope.

The final audit is bounded, not an exhaustive market survey. No third-party artwork or implementation code was copied. New entries remain candidates, and the compatibility matrix is a proposed closed qualification surface, not a feature claim. All 24 semantic qualification cases are unexecuted.
