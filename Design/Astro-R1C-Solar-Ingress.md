# Astro R1C — solar ingress, not astrological interpretation

Four distinct geocentric solar event catalogs, 2001–2050 inclusive, with one
preceding and one succeeding transition per reference as edge witnesses.

| Reference | Transitions | Source calculation |
|---|---:|---|
| IAU constellations | 650 | Astropy 7.2.0 / ERFA, apparent Sun, B1875 Roman 1987 boundary cells |
| Tropical equal-angle zodiac | 600 | Astropy / ERFA true ecliptic and equinox of date |
| Fagan/Bradley | 600 | Astropy / ERFA, ecliptic of date minus the published zero point (below) |
| Lahiri | 600 | same method, its own published zero point (below) |
| Total | 2450 | +8 edge witnesses |

**49,125 bytes** of runtime JSON; no numerical engine, Python, external Swift
dependency, ephemeris coefficients, planet positions or network in the Swift
targets. The previous calendar catalog remains independent. Exact generated
data SHA256 26ae4b9ab7a4df79671ada9df4fdf123f9d277b4bd11490deb752e780275fab1.

The 47 identifiers remain interoperable; four purpose-specific auto choices
now resolve to these four bundled streams. Remaining 45 sidereal conventions
and explicit non-provider-defined coordinate methods are unavailable in this
release candidate and throw, rather than silently remap. No universal claim
that one convention is culturally preferred. No national, religious or
observational calendar certification, and no astrological predictions.
The IAU model uses 13 unequal constellation regions, including Ophiuchus;
the zodiac models use 12 equal angular sectors, not IAU boundaries.

## Reproducible offline generation vs runtime

`Qualification/AstroSolar/generate.py` is a private qualification-side
producer, separate from the Swift package; its CI job installs pinned
preexisting numerical tools, samples daily with an independent offset grid,
then vector-bisects every crossing to a numerical bracket of <=0.25 seconds.
This is algorithmic convergence, **not physical time accuracy**. The Swift
resource contains nearest-minute **modelled UTC** labels using the producer's
frozen known leap-second history, not future observed UTC, an exact instant,
an uncertainty bound, or a location/visibility prediction. Local day
projection uses the existing nominal UTC policy with Foundation zones and
preserves the original timestamp. R1B unspecified UT retains its own policy.

Provider documentation:
- https://docs.astropy.org/en/stable/api/astropy.coordinates.get_sun.html
- https://docs.astropy.org/en/stable/api/astropy.coordinates.get_constellation.html
- https://cdsarc.cds.unistra.fr/viz-bin/ReadMe/VI/42 (Roman boundary data)
- https://iauarchive.eso.org/public/themes/constellations/

## Sidereal zero points

Both series take the apparent geocentric Sun on the true ecliptic of date
and subtract an ayanamsha: a published value at a published epoch, carried
to the date with IAU 2006 general precession and IAU 2000A nutation.

| Reference | Published zero point | Source |
|---|---|---|
| Fagan/Bradley | Mean longitude of the vernal point 335°57′28.64″ at B1950.0, so ayanamsha 24°02′31.36″ | [astrologysoftware.com dictionary, "Sidereal"](https://astrologysoftware.com/community/learn/dictionary/sidereal.html) |
| Lahiri | True longitude 23°15′00″ of the initial point on 21 March 1956, 0h | [Calendar Reform Committee 1955, as cited by the IAU symposium paper](https://cambridge.org/core/journals/symposium-international-astronomical-union/article/effect-of-the-new-equinox-definition-on-the-zeropoint-of-longitude-of-the-indian-calendar/93E5CF48518F9C350FB67FFC82E27187) |

The Indian Astronomical Ephemeris later printed 23°15′00.658″ in some
editions. The difference moves an entry by about 16 seconds.

## Rights review, 2026-12-24

Revision r1 (releases 0.1.0 to 0.3.0) computed the two sidereal series with
Swiss Ephemeris through pyswisseph. Astrodienst offers that software under
the AGPL or a paid licence. No Swiss Ephemeris code was ever part of the
package, and the output of a program is in general not covered by the
program's licence, but the generator script imported an AGPL module inside
an Apache-2.0 repository, and the review stayed open.

Revision r2 removes the question. The generator uses only Astropy and ERFA
(both BSD-3-Clause) and the zero points above. IAU and tropical rows are
identical to r1. Of the 1,204 sidereal rows, 296 move by one minute and
none by more. Two Lahiri entries that r1 put at 00:00 UTC now fall at 23:59
on the day before: 14 May 2022 and 16 August 2049.

The identifiers in `SiderealConvention` still name the Swiss Ephemeris modes,
for interoperability. Credits are in [THIRD_PARTY_NOTICES](../THIRD_PARTY_NOTICES.md).
This records our reading of the licences; it is not legal advice.

## Evidence

All 2,458 rows repeated on the half-day-offset scan. The generation
workflow recomputes the catalog and compares it byte for byte whenever a pull
request changes the generator or the data. (In r1, all 600 tropical transitions
agreed with an independent Swiss Ephemeris calculation within 1 minute.)
The standalone Python verifier checks chronology, distinct identities,
all annual cycles and edge witnesses, data and evidence digest, and:

- 200 cardinal tropical crossings vs R1B seasons: max 2 minutes.
- Royal Observatory of Belgium 2026: 11 of 12 within 1 minute; December
  solstice entry in their Belgian-time table differs by 60 minutes after
  timezone conversion. Preserve that discrepancy, do not overwrite the
  catalog; the 20:50 model UTC value agrees with other reference evidence.
- 13 comparisons with a secondary published 2026 IAU crossing bracket
  table: max distance from its bracket 59 seconds; not an IAU-issued time
  table and not proof of every predicted event.
- Two 2026 January sidereal day windows from published Astrodienst daily
  tables; independent of the generator since r2, but not an all-year oracle.
  No independent absolute accuracy claim for these sidereal series.

The data witness records source URLs and transcribed comparison values.
All queries keep explicit reference and provenance, rejecting unsupported
years/projections and selecting local day only after zone conversion.
The license gate closed with r2; the visual evidence is in Astro R2.
