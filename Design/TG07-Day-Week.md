# TG07 — Day Card, Day Folio, Week Strip, Week Grid

Status: implementation and native qualification candidate.
TG07 adds four original R2 geometry profiles to the six preceding profiles.

## Temporal and localization contract

The standard calendar remains Gregorian/ISO, with the original bounded civil
granules and separate CivilTime, Instant and elapsed-duration domains. No
additional calendar systems or new civil granules are admitted. Gregorian
arithmetic and ISO week affiliation are not changed by a locale.

A first, intentionally closed localization candidate set comprises en_US,
en_GB, de_DE and fr_FR. New profiles use GregorianPresentationLocale rather
than admitting arbitrary identifiers. GregorianPresentation resolves the
regional first weekday from Foundation Calendar and permits an explicit
override; this is display policy, not ISO week semantics. Monday–Sunday
ISO-week identities are preserved even in en_US. A separate displayWeek
(containing a supplied day) yields seven chronological days beginning on the
chosen weekday, with a localized date-range title and no ISO week identity.
The start and end are civil dates (not timestamps). No implicit current date.

CalendarBridge obtains calendar arithmetic from Foundation Calendar, date names
and day numbers from localized DateFormatter templates, and inclusive date
range labels from DateIntervalFormatter, explicitly fixing Gregorian calendar
and UTC structural carrier after setting locale. Locale weekend detection is
an opt-in query and does not determine first-weekday policy or silently mute
dates. Existing profiles preserve their prior explicit inputs and render bytes.
The new F0 locale set is a candidate until all native labels and glyphs are
visually reviewed; locale/ICU-version byte identity is not promised. The
older free-form CalendarBridge initializer remains source-compatible and is
not an assertion that arbitrary locales are visually qualified.

Named zones are already supported by CalendarBridge.hostDayBounds: the
Foundation DateInterval of a specified civil day (23/24/25 elapsed hours as
appropriate) is neither a nominal 24-hour layout nor an exact TT interval.
TG07 does not introduce time-of-day geometry, ambiguous-time resolution or
zone-derived date shifts. UTC in date formatting is a structural carrier, not
a user's local timezone. Future clock/timetable profiles must explicitly
resolve nonexistent/repeated local times and distinguish nominal coordinates
from elapsed durations. No timezone is inferred from language/region.

Apple Foundation API references:
- [Calendar](https://developer.apple.com/documentation/foundation/calendar/)
- [Calendar.firstWeekday](https://developer.apple.com/documentation/foundation/calendar/firstweekday)
- [Locale.firstDayOfWeek](https://developer.apple.com/documentation/foundation/locale/firstdayofweek) (modern explicit locale preference; the broadly supported Calendar property is used here)
- [Date.FormatStyle](https://developer.apple.com/documentation/foundation/date/formatstyle) (modern alternative for localized formatting; explicit calendar, locale and zone)
- [DateIntervalFormatter.calendar](https://developer.apple.com/documentation/foundation/dateintervalformatter/calendar)
- [DateIntervalFormatter.timeZone](https://developer.apple.com/documentation/foundation/dateintervalformatter/timezone)

Application-owned terminology, tooltips and instructions should use
resource-based localization (String Catalog/.strings with an explicit
selected locale); Foundation owns calendar/date text, not application copy.
TG07 adds no translated UI chrome and does not claim general app localization.

### Deferred by product decision

RTL shaping/layout and non-Gregorian calendars (including Islamic and Chinese
calendar traditions) are outside initial scope. No superficial compatibility
claim; any later expansion needs language/calendar-specific expert review,
qualified glyph coverage and independent cultural-calendar test fixtures.

TG08 is the next wave: fiscal periodization over Gregorian civil dates.
Separate fiscal start month and explicit naming convention from locale,
week start and calendar identity. Initial date-aligned fiscal years and
quarters are distinct semantic groupings, not a calendar-system switch;
retail 4-4-5, leap-week conventions and organization-specific closing rules
need explicit later contracts rather than silent assumptions.

## Components and profile geometry

DayWeekProjection uses existing CivilDate and CalendarBridge. DayWeekLayout
derives fixed component regions from A0 type/space/stroke/layout tokens:
- Day Card: one typographic date face, display numeral, localized month/year
  and weekday; no arbitrary body.
- Day Folio: same date face with quiet vertical divider and bounded editorial
  body on the right, first line display heading, up to three supplied lines.
- Week Strip: seven equal faces, horizontal or vertical, localized date
  interval heading and explicit ISO identity only when supplied.
- Week Grid: seven generous horizontal day faces, up to two body lines each,
  no hourly coordinate. Both week profiles have shared header/marker budgets.

DayWeekRenderer uses the already-qualified MonthComponents label, surface and
annotation builders. Structure/highlight/annotation use identical reserved
geometry. Content mode only for folio/grid; pre-segmented plain text, no
automatic shrinking/wrapping, HTML, event editing or implicit overflow.
An invalid context/profile, out-of-extent explicit anchor, coarse range,
excess marker count, too-small viewport or non-fitting text is refused.
Ranges are inclusive, unioned and clipped; one band per contiguous visible
run in the strip direction. Single selection and marker shapes remain distinct.
A visible day always carries an exact data-date; explicit ISO identity exports
a separate data-iso-week. Day labels localize without changing those anchors.

The native fixtures differ intentionally from the decorative A0 gallery
viewport; no requested copy of its decorative header/footer or exact pixels.
Typeface-sensitive glyph origins may differ across themes while component
regions remain fixed. Within the same theme, date label geometry must remain
exact across modes. F0 outlines preserve labels as semantic metadata but
are not editable ordinary text; full accessibility and print-size review are
not admitted.

## Qualification

`swift run -c release temporal-day-week-specimens /path/to/empty/output`
on macOS generates 91 native outlined SVGs: 85 profile/orientation/mode/theme
combinations plus six focused locale/ISO-year/leap-day/display-week fixtures.
The independent Python verifier checks the fixed census and canonical day
coverage, locale words for bounded fixture locales, ISO-vs-display identity,
actual glyph path bounds, token paints, content text, range geometry, marker
shape/order, contrast, mode geometry and PNG dimensions. Swift unit tests
cover locale defaults/overrides, DST bounds, localized labels, admission and
mode geometry. Same-run byte replay and independent librsvg rasterization
are required; actual visual review is a separate promotion gate.
