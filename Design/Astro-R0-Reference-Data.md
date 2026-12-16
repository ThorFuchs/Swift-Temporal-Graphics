# Astro R0 — typed astronomical reference data and convention identities

Status: implementation and qualification candidate atop TG08 R3. No new
geometry profile, model of astrological prediction, geographic inference,
live service, ephemeris algorithm, zodiac transform or calendar system.

## Optional module boundary

`TemporalAstronomy` depends on TemporalCore and system Foundation only.
TemporalGraphics and TemporalSVG do not depend on it. It observes facts,
selects identities and projects explicitly admitted reported dates; it does
not schedule or discover events. Existing four temporal types are unchanged.

`AstronomicalTimestamp` combines existing day-granule CivilDate and
minute-granule CivilTime with the provider's stated astronomical time scale.
Minute precision is source formatting, not a claim of absolute ±30-second
accuracy. The timestamp is never a TemporalInstant, TT, elapsed SI duration
or guaranteed true event time. UT1, UTC, TAI, TT and TDB are distinct names;
unspecified UT is separate. R0 imports USNO annual values as unspecified UT:
the lunar phase table describes Universal Time and the seasons display table
also says Universal Time (the seasons API examples use the term UTC even for
historical years before UTC existed). Preserve the source label conservatively.

`AstronomicalEvent` has the four principal lunar phases and six Earth-orbit
events (equinoxes/solstices named by month, perihelion/aphelion). These are
global event labels, not observed phase orientation or location-dependent
visibility. `AstronomicalCalendarBridge` returns the reported reference day,
or nominal display day in a named time zone from an explicitly UTC-labelled
minute, or an explicitly approximate UT-as-UTC minute. Strict policy admits
neither TT nor UT as UTC. Preserve the original timestamp and projection
policy in every result. Boundary instants may be uncertain: displayed minute
projection is not proof of actual event day. No implicit zone, current locale,
instant construction or conversion of leap seconds.

## Offline reference snapshots

USNO public API ([docs](https://aa.usno.navy.mil/data/api), version 4.0.1),
annual 1700–2100. Input bytes supplied by caller, maximum 128 KiB, immutable
manifest with exact query URL derived from kind/year, retrieval civil date,
representation, API version and SHA256. A digest verifies bytes against a
separately trusted manifest, not authenticity. A caller supplies SHA256
implementation; Apple CryptoKit adapter requires its platform availability
(macOS 10.15 / iOS 13 / tvOS 13 / watchOS 6 or later), without raising the
package deployment target. Linux CI uses
/usr/bin/sha256sum only in tests. No network, external dependency, shell or
filesystem inside importer. Source reports are checked before admission:
year, API version, errors, count, actual civil dates, HH:MM ASCII grammar,
chronological order, lunar cyclic succession and conservative 4–10 day
spacing/annual endpoint sanity windows, six expected orbit events and
zero time-zone offset/disabled DST. The heuristics are admission checks,
not validation of physical accuracy or proof of arbitrary annual completeness.

The 2026 fixtures are **transcriptions of reference facts**, not downloaded
raw wire bytes. Both API responses and human-readable USNO tables were
consulted 2026-12-16. Independently transcribed phase-column table and
orbit event table in Python qualify all 56 values against fixture JSON.
SHA256 hashes refer only to these fixture bytes, not the original API
response. Original byte imports must be marked separately. The sources:
- [2026 phase API](https://aa.usno.navy.mil/api/moon/phases/year?year=2026)
- [2026 phase table](https://aa.usno.navy.mil/calculated/moon/phases?year=2026)
- [2026 orbit API](https://aa.usno.navy.mil/api/seasons?year=2026)
- [2026 orbit table without DST](https://aa.usno.navy.mil/calculated/seasons?dst=false&submit=Get+Data&tz=0.00&tz_label=false&tz_sign=-1&year=2026)
- [USNO time-scale clarification](https://aa.usno.navy.mil/faq/UT)

## Named celestial projection reference registry

Three distinct domains: 88 IAU constellation identities (three-letter
abbreviations per [IAU](https://www.iau.org/IAU/Astronomy-FAQs/Constellations.aspx)),
12 equal (30-degree) zodiac sectors, and 47 explicitly versioned Swiss
Ephemeris reference identities. Neither the 13 conventional solar-path IAU
constellations nor the 12 equal sectors are a replacement for the other. IAU
boundary intersection and apparent solar paths require a later qualified
boundary dataset, reference frame, observer/epoch and transformation model.

`SiderealConvention` is a closed Int enum with stable interop IDs 0–46;
names and provider symbols are discoverable and no invalid raw ID defaults
silently. A user-defined ID 255 requires a separate model and is refused.
Cross-checked public facts:
- [Pinned Swiss Ephemeris public header, 2.10.04](https://github.com/aloistr/swisseph/blob/e28c26536716e03c4530c93d08996e8d1fbb6a23/swephexp.h)
  blob 6c5baff92c64c64da6447c7b8044efe6ffd1480e.
- [Swiss Ephemeris 3.01.00 section 2.8 and appendix F](https://www.astro.com/swisseph/swisseph3.htm?lang=e).
  ID 43 is listed as Lahiri 1940 but its table symbol is SE_SIDM_MANJULA;
  pinned public header defines SE_SIDM_LAHIRI_1940 = 43 and comments out
  MANJULA. Preserve numeric identity and actual pinned header symbol, do not
  pretend the documentation agrees on the spelling. Public names/IDs are
  interop facts, no foreign implementation or ephemeris files copied.
- [Swiss Ephemeris API projection options](https://www.astro.com/swisseph/doc/pyswisseph3.htm)
  define different ecliptic/plane projections; provider version and method
  must be separately recorded in a future qualified calculation. No simple
  subtraction of an offset or expectation that every method supports every ID.
  J2000/J1900/B1950 are standard equinox references; flag accordingly, not
  implied astrological traditions.

`CelestialProjectionSelection.automatic(purpose)` resolves:
- generalAstronomy (default): IAU constellations (scientific identity request,
  not a boundary classifier).
- explicit tropicalZodiac purpose: tropical ecliptic-of-date.
- explicit westernSidereal: Fagan/Bradley (ID 0, Swiss Ephemeris documented
  default when sidereal mode requested).
- explicit indianSidereal: Lahiri (ID 1, common named traditional option;
  not a claim of competence in all Indian calendars or a universal standard).
- explicit selection: any of 47 identities, with chosen method; no
  geographic/locale inference, no silent fallback and no provider support claim.

`ZodiacLongitude` performs only the pure integer half-open sector
classification of externally supplied microarcsecond coordinates already in
the explicitly selected zodiac reference. Reject outside [0,360 degrees),
different requested references and invalid uncertainty bounds; nominal
classification is separate from certain classification, which requires an
explicit supplied bound not crossing into another sector (including wrap).
No physical position, ephemeris value, ayanamsha, coordinate transformation,
or IAU membership computed. No Swiss Ephemeris runtime or licensed algorithm.

## Qualification

Python verifies both full USNO transcriptions and hashes, 47 registry IDs
and header symbols, 88 IAU codes. Swift unit tests use actual digest providers
(CryptoKit on macOS, OS SHA256 tool in Linux tests) and check 56 event facts,
tamper/malformed/duplicate/unknown header refusals, scale and precision,
local date across UTC midnight/year and seasonal DST, auto policy and all
47 choices, zodiac half-open boundaries and uncertainty/refusal. TG05–TG08
native qualification remains mandatory. No Astro rendering in this wave;
provider accuracy, IAU membership, time-scale conversion accuracy and
physical visibility remain separate future gates.
