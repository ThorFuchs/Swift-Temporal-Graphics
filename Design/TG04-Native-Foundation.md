# TG04 — Native foundation and first vertical slice (R0 candidate)

## Temporal semantic boundary

The design follows the existing four-family temporal model; these Swift names avoid collision with Foundation and the Swift standard library.

| Semantic family | Swift value | Contract implemented here |
| --- | --- | --- |
| Date | CivilDate | Atomic calendar granule, calendar identity, eight kinds; typed coordinates, exact Gregorian validity, no cross-granularity total order. |
| Time | CivilTime | Six distinct contiguous precision signatures; nominal-day coverage; omitted precision is not zero. |
| Instant | TemporalInstant | Exact signed integer nanoseconds from TT/J2000; translation by duration and instant subtraction. |
| Duration | TemporalDuration | Exact signed SI nanoseconds; addition, subtraction and comparison. |

The initial calendar profile is bounded to CE years 1600–9999, Gregorian civil arithmetic and ISO week-years. Decades start at a multiple of ten; ordinal centuries and millennia start at year 1 modulo 100 or 1000. Granules with bounds outside the profile are refused by coverage projection. Calendar identity is not locale, timezone or the display's first weekday. CivilDateRange is only a bounded inclusive same-domain range, not a generic SP1 implementation. ExactInteger is a minimal local signed decimal magnitude implementation, memory-bounded rather than Int64-bounded. It deliberately omits general multiplication, rational operations, Parts, units and wire codecs in this wave. Swift Hashable supports local structural collections; it does not select language-level keyability.

TemporalFoundation uses Foundation.Calendar for checked period arithmetic and locale-aware labels. A fixed UTC structural carrier is internal. Zone-specific host-day bounds require an explicit zone identifier and a round-trip valid local noon; skipped or unsupported days fail. Bounds are Foundation DateIntervals, not exact TT intervals. Host zone-data version is not pinned here. No implicit Foundation.Date/Unix conversion to TemporalInstant, leap-second tables, gap/fold instant resolver, live clock, civil Time shift semantics, or native Core conformance claim. These require explicit subsequent contracts and qualification.

## Five targets, strict dependency direction

- TemporalCore: value semantics; no Foundation or graphics dependency.
- TemporalFoundation: explicit Foundation.Calendar/DateComponents/DateFormatter bridge; no appearance.
- TemporalDesign: typed A0 token resource. SwiftPM reads the exact existing atlas-tokens.json, not a second hand-maintained palette.
- TemporalGraphics: finite month projection, independent grid geometry, component builders, scene and injected text measurement. Apple CoreText adapter is separately gated by platform import.
- TemporalSVG: passive static SVG first backend. No UI, JavaScript, URLs, external resources or arbitrary markup.

Dependency graph: Core <- Foundation; Core + Foundation + Design <- Graphics <- SVG. SVG also reads Core anchors. Higher layers never supply temporal validity to lower layers.

## First slice: R2 month-grid and month-folio

MonthProjection admits a single month and yields seven-column cells and localized labels; padding has no date. PeriodGrid owns frame geometry with fixed rows and an explicit finite viewport. MonthComponents owns typed element roles, token resolution and placement, and MonthRenderer composes those components. The same profile/extent/size and measurement contract yield the same cell positions across themes and modes. Text is measured, not sized from character count. Infeasible text or annotation overflow fails visibly as an error instead of clipping. The SVG serializer escapes all text and records date identity on anchored visual elements.

| Mode | month-grid | month-folio | R0 admitted content |
| --- | --- | --- | --- |
| structure | yes | yes | date labels, weekday labels, title, padding |
| highlight | yes | yes | supplied day set and day ranges clipped to visible extent, bands split by week |
| annotation | yes | yes | up to three ordered colored dots per day |
| content | no | yes | one bounded, nonempty single-line plain-text body per supplied day; empty bodies allowed |

No arbitrary mode stacking, adjacent-month fillers, analytical encodings, icons, multiline rich text or arbitrary vector content in R0. Range bands represent the union of visible range coverage; no source-occurrence provenance is claimed for band segments. Further kernels and profile admission remain parked. Theme typography is a stack, not a pinned font asset. CoreText measurement takes an explicit concrete font binding; independent SVG rasterization with matching font files and print/output mapping is not qualified.

## Qualification contract

SwiftPM tests cover invalid granules, distinct precision, exact-integer arithmetic beyond machine word range, civil period and ISO-week boundaries, DST host-day lengths and skipped days. Rendering tests exercise 4 modes, 5 themes, padding, range splits, role geometry, escaping, deterministic serialization and refused inputs. Fixture metrics are synthetic, exclusively for structural assertions, not a visual baseline. CI candidate runs debug/release tests and A0 replay on macOS and Linux; platform execution must be observed before claiming pass. No automatic release/tag or main merge follows merely from authoring the candidate.

Gold standard is the A0 design reference, not a qualification assertion. Next: pin actual font files and provider, generate native month specimens, compare against A0 geometry/typography/color/contrast and rasterized output, test small and print viewports, then qualify the remaining profile/kernel families.
