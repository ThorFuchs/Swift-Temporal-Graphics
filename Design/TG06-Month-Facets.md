# TG06 — Multi-month, quarter, half-year and year

Status: native implementation and qualification candidate.

## Semantic contract

The four R2 period-facet profiles share one projection, one layout and one
renderer. `MonthFacetPeriod.months` is an inclusive range of 2–12 consecutive
month granules (cross-year allowed); quarter and year receive their existing
typed civil granules. Half-year is an explicit Gregorian grouping of six
months of a typed year, with `GregorianHalf.first/second`; it is not an
invented fifth temporal primitive. Fiscal calendars are not admitted.
CalendarBridge supplies day enumeration, first weekday and localized labels.
A civil day never becomes an elapsed-time coordinate, even around DST.

`MonthFacetProjection` composes existing MonthProjection values. Month title
anchors are month granules; day labels retain one exact day granule each.
Blank slots have no borrowed neighbouring dates. Cross-year facet titles
include their year. Quarter and half-year labels use neutral Q/H notation;
this narrow first edition does not claim complete localization.

## Shared rendering contract

`MonthFacetLayout`: up to three columns, chronological row-major facets,
equal month widths and heights, fixed six-week slot budget. The main heading,
month heading, weekday row and cell geometry derive from the existing A0
tokens; all themes and three modes share the same cell geometry. Compact
markers use half the standard marker radius, plus shape redundancy. The
existing MonthComponents builds surfaces, labels and marker shapes; existing
standalone month profiles keep their original defaults.

`MonthFacetMode`: structure, highlight, annotation only (R2 catalogue).
Direct day selections and annotation anchors outside the visible set are
refused. Inclusive day-granular ranges are unioned, clipped to admitted
days, split by week and by month; no implicit selection of padding. A direct
selection inside a range remains explicit and has its own outline. Marker
order is supplied order, 0–3 per day, with stable reserved marker space.
No hidden layout mode, automatic shrink, wrapping or partial rendering.
A too-small viewport or non-fitting heading is refused. No interactive
calendar, time-axis, content editing, resource scheduling or EventKit access.

## Native execution

`swift run -c release temporal-facet-specimens /path/to/empty/output`
on macOS generates 63 original outlined SVGs: 4 profiles × 3 modes ×
5 themes, plus German Sunday-first non-leap annual, two-month six-row
and five-month cross-year leap fixtures. The 900-unit wide specimens
use mode-invariant heights 410/680/940/1200 according to panel row count.
They are **not pixel replicas of the A0 reference viewport**: fixed rows,
readability and reserved markers require a revised canvas.

The unit tests cover semantic counts, invalid ranges, crossed years,
annotation overflow, viewport rejection, anchor set/ordering, mode and
theme geometry and month-boundary range splitting. CI runs both SwiftPM
configurations on macOS and Linux, replays the original A0 generator,
checks the TG05 reviewed reference gate, then renders and independently
qualifies all TG06 SVGs twice on macOS and rasterizes 63 PNGs using librsvg.
Python verifies the expected specimen census independently of Swift, actual
civil date coverage and positions, glyph Bézier ink bounds, font identity,
day and facet anchors, marker shapes/order, label/marker separation,
range/run clipping, token paint, contrast and viewport containment.

No TG06 visual goldens until the actual raster artifacts have been reviewed.
No broad localization, assistive-technology, print-size or 31-profile
conformance claim. TG06 is a separate stacked candidate on TG05.
