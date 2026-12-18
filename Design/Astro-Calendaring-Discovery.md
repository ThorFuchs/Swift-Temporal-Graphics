# Astronomical calendaring — discovery and scope gate

Status: research candidate only; no dependency or astronomical feature admitted.

Astronomy is a reproducible physical/coordinate/event domain. Astrology adds
cultural conventions and interpretations; the engine does not endorse
predictive, medical, agricultural, or personality claims associated with them.
Astronomical observations and calculations are not a new civil calendar.
They should project onto existing civil dates through a caller-supplied zone.

## Reference systems

| Subject | Authoritative/reference source | Candidate treatment |
|---|---|---|
| Four principal lunar phases | [USNO API](https://aa.usno.navy.mil/data/api.html), [phase table](https://aa.usno.navy.mil/data/MoonPhases) | Immutable event snapshots with cited provenance and minute precision, documented coverage 1700–2100 |
| Equinoxes/solstices, perihelion/aphelion | [USNO seasons](https://aa.usno.navy.mil/data/Earth_Seasons) | Chronological events; March/June/September/December names; hemisphere explicit for seasonal words |
| Planetary/lunar position | [JPL Horizons](https://ssd.jpl.nasa.gov/horizons/manual.html) | Independent reference vectors/ephemerides; explicit model, origin, frame, epoch, time scale and apparent/geometric convention |
| 88 constellations | [IAU constellation boundaries](https://www.iau.org/IAU/Astronomy-FAQs/Constellations.aspx) | Boundary data, not fuzzy zodiac dates; transform coordinates to the required boundary frame and epoch before classification |
| Reference transformations | [IAU SOFA](https://www.iausofa.org/) | Standards source; license and scope review before integration |
| Small offline calculation kernel | [Astronomy Engine](https://github.com/cosinekitty/astronomy) | MIT-licensed C candidate, author reports approximately one-arcminute design accuracy; independently qualify events and supported interval before binding |
| Astrology-oriented provider | [Swiss Ephemeris](https://www.astro.com/swisseph/swisseph.htm) | AGPL or professional license per vendor; not a default dependency |

USNO phase output describes Universal Time at minute precision. Do not silently
label it exact UTC or TT; preserve source scale and precision and define an
explicit time-scale adapter and tolerance. Do not imply table timestamps have
second or nanosecond accuracy. Source data snapshots must be versioned and
hash-pinned (including query, retrieval date, metadata and source identifier);
runtime renderer must not call web services. JPL reference checks are distinct
from offline algorithm claims. No ephemeris data redistributed in TG08.

## Coordinate distinctions

- Astronomical constellation: a region bounded by IAU sky coordinates, with
  unequal angular widths. The apparent Sun crosses 13 conventional IAU zodiac
  constellations including Ophiuchus (see [IAU FAQ](https://iau.org/IAU/IAU/Astronomy-FAQs/FAQs.aspx)).
- Tropical zodiac: explicitly twelve 30-degree ecliptic longitude intervals
  relative to the chosen equinox/coordinate convention.
- Sidereal zodiac: a twelve-sector cultural convention with explicitly named
  zero-point/ayanamsha, epoch, model and version; no unqualified "sidereal"
  default. Do not equate either zodiac with IAU constellations.
- Lunar/lunisolar civil calendars (Islamic, Chinese, etc.) have additional
  cultural calendrical rules, observations or declarations. An astronomical
  new moon alone is not a substitute. Stay out of current calendar scope.
- Geocentric principal lunar phases can be projected to civil date labels by
  zone. Moonrise/set, visual crescent orientation and visibility require
  observer/location and additional model parameters; not geocentric phase
  labels. A point-in-time event and a continuous phase interval are distinct.

## Proposed staged implementation (not approved yet)

1. Astro R0: schema only, plus bounded offline fixture importer for USNO
   principal lunar phases/equinox/solstice. Named time scale and precision;
   explicitly convert to an existing temporal anchor. Verify year/zone
   boundaries and provenance; no new calendar system and no runtime I/O.
2. Astro R1: optional separate astronomical computation provider, compare
   against independent USNO/JPL data with justified angular/time tolerances;
   choose range, model, license, time scale, observer convention and
   precision before admitting public API.
3. Astro R2: reusable moon phase marks and lunar-cycle strip, solar seasonal
   marks, optional astronomical event overlay onto existing day/month/year
   views, with accessible descriptions. A schematic phase glyph does not
   imply local orientation or observed visibility. No extra zodiac glyph
   font admitted until independently qualified.
4. Only if explicitly requested later: separate IAU constellation projection
   and user-selected tropical/sidereal sector conventions. No default
   astrological claims, horoscope engine or cultural-calendar qualification.

This path does not change Gregorian default, TG07 locale policy or TG08 fiscal
periods. All candidate provider APIs and licensing require exact-version review.
