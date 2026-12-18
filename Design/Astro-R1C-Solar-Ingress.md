# Astro R1C — solar ingress, not astrological interpretation

Four distinct geocentric solar event catalogs, 2001–2050 inclusive, with one
preceding and one succeeding transition per reference as edge witnesses.

| Reference | Transitions | Source calculation |
|---|---:|---|
| IAU constellations | 650 | Astropy 7.2.0 / ERFA, apparent Sun, B1875 Roman 1987 boundary cells |
| Tropical equal-angle zodiac | 600 | Astropy / ERFA true ecliptic and equinox of date |
| Fagan/Bradley | 600 | Swiss Ephemeris 2.10.03 Moshier, provider-defined sidereal |
| Lahiri | 600 | same provider and explicit separate mode |
| Total | 2450 | +8 edge witnesses |

**49,123 bytes** of runtime JSON; no numerical engine, Python, external Swift
dependency, ephemeris coefficients, planet positions or network in the Swift
targets. The previous calendar catalog remains independent. Exact generated
data SHA256 9264af6d594a31ad7da2333031aaf997369ac97ed1c118770bcfc83705f157ca.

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
- https://www.astro.com/swisseph/doc/pyswisseph3.htm

The numerical generator imports Astropy/ERFA and the existing AGPL
pyswisseph tool in the isolated private CI job. No Swiss library or source
is vendored or linked into Swift. **Public redistribution review remains a
gate** for the generator/dependency arrangement and generated sidereal data;
we make no legal determination or relicense upstream code.

## Evidence

Generation run 49777198467, job 153350791615; recovered compressed numeric
output checked against the exact generated hash. All 2,458 rows repeated
on the half-day-offset scan. All 600 tropical transitions (plus edges)
cross-checked with independent Swiss Moshier calculation: maximum 1 minute.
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
  tables; same provider family, not an independent all-year oracle.
  No independent absolute accuracy claim for these sidereal series.

The data witness records source URLs and transcribed comparison values.
All queries keep explicit reference and provenance, rejecting unsupported
years/projections and selecting local day only after zone conversion.
The public release requires the license gate plus reviewed visual evidence.
