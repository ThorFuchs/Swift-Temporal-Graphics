# Native architecture — R0

Status: design proposal, no production or conformance claims.

1. Temporal values: separate civil date granules, civil time, absolute instant and elapsed duration. Preserve calendar identity and granularity; use explicit spans of compatible units. Foundation.Date is not the public civil-date carrier.
2. Calendar adapter: explicit calendar identifier, periodization, supported era/range, weekday rules and calendar arithmetic. Initial candidate Gregorian and ISO week rules. Keep locale, calendar rules, time zone and display week start distinct. Foundation is an implementation dependency, not semantic authority for unspecified policy.
3. Projection: resolve finite visible extent; decompose periods; establish cell identifiers, membership, clipping and source correspondence. Calendar cells can be empty, filled with neighboring dates, or true padding; do not conflate.
4. Layout: six candidate kernels — period-grid, period-strip, period-facets, civil-time-lanes, agenda-flow, cyclic-layout. Distinguish civil-time coordinates from elapsed duration. Overlap handling changes display lanes only, never source facts.
5. Appearance: separate styles, typography, labels, highlight shapes, badges and optional static cell bodies from temporal identity. Keep content measurement separate from semantic projection.
6. Static rendering: produce a portable scene and vector export through a qualified native backend; SVG first candidate, PDF/PNG target formats. No UI runtime or hidden current time.

## Semantic safeguards

Explicit viewport for empty input. Finite budgets. Invalid or unsupported calendar inputs diagnose, never silently clamp. Count unique civil days separately from source occurrences. Aggregate numerical values only under declared allocation/reduction. Cross-day entries require explicit splitting/context; nominal days are not always 24 elapsed hours. A clock must not invent omitted precision. Calendar systems and locales need independent qualification; identical output across platform versions is a goal, not an established fact.

## Delivery plan

T01 temporal foundation; T02 period projection; T03 classic calendars; T04 appearance and content admission; T05 analytical encoding; T06 static agenda/timetable; T07 cyclic layouts and clocks; T08 conformance and visual specimen gallery. Exact package boundaries, public names, API and backend bindings remain open.
