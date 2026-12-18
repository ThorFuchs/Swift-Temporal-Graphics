# Astro R1B — Bounded offline calendar event catalog

## Admission and budget

- 2001–2050 inclusive: 50 reference calendar years (not a rolling window).
- 2,774 minute-label events: 618 new moons, 619 first quarters, 619 full moons,
  618 last quarters; 50 each of March/September equinox, June/December
  solstice, perihelion and aphelion.
- Runtime resources: 56,551-byte events JSON plus 2,006-byte manifest.
  Only the opt-in TemporalAstronomy target owns these resources.
- No third-party runtime dependency, planetary theory, coefficient tables,
  dynamic ephemeris, network request, location permission or engine.
- Source witnesses and independent Python checks are qualification-only,
  not runtime resources. No core-type or design token changes.

## Source and rights

The catalog transcribes numeric calendar facts from published Fred Espenak
tables with the source-requested attribution; the pages explicitly permit
data reproduction with credit. The normalized data omit eclipse annotations,
distances and all non-calendar columns. These published source labels are
retained as unspecified universal time in the existing R0 domain model.

| Source | Published time label |
|---|---|
| [Moon Phases Table courtesy of Fred Espenak, www.Astropixels.com](https://astropixels.com/ephemeris/phasescat/phases2001.html) | Universal Time (UT) |
| [Solstice and Equinox Table Courtesy of Fred Espenak, www.Astropixels.com](https://astropixels.com/ephemeris/soleq2001.html) | Greenwich Mean Time (GMT) |
| [Earth perihelion and aphelion Table Courtesy of Fred Espenak, www.Astropixels.com](https://astropixels.com/ephemeris/perap/perap2001.html) | Greenwich Mean Time (GMT) |

US Naval Observatory [annual lunar phases](https://aa.usno.navy.mil/data/MoonPhases)
and [Earth seasons](https://aa.usno.navy.mil/data/Earth_Seasons) form the
separate comparison reference for 2025 and the existing R0 2026 fixtures.
USNO data do not overwrite or selectively replace the released catalog.

## Representation and contract

Schema 1 rows contain six integers: year, month, day, hour, minute, event code.
Codes 0–3 are principal lunar phases in cycle order; 4–9 are the six
EarthOrbitEvent cases in chronological annual order. The rows are strictly
lexicographically ordered. The Swift decoder validates a release-pinned
manifest SHA-256, event size and SHA-256, schema, coordinate validity,
global phase order, cardinalities and annual orbit event sequence.
The original event, source attribution and day projection policy remain
accessible to callers. Apple CryptoKit is the convenience digest provider;
other platforms supply the existing SnapshotSHA256 protocol.

### Calendar projection

The provider's minute label is not an exact instant or a certified error
interval. The source-reported date is valid as a direct display. Local civil
day projection is opt-in with approximateUTAsUTC(zoneIdentifier:) and
Foundation timezone conversion. Reject a strict UTC policy on unspecified
UT. This is not a true UTC, UT1, TT or leap-second conversion. Future table
predictions, source rounding and uncertain Earth rotation may affect the
real event time or local day near midnight. We do not infer observational
visibility or use this as a religious-calendar authority.

Source-year query and projected civil-year query are distinct. Projected
year reads adjacent source years and filters after converting nominal days.
For example: first quarter at 2030-12-31 13:36 (UT) projects into 2031-01-01
in Pacific/Kiritimati under the explicit approximation. Source intervals
outside 2001–2050 fail explicitly. The edge witness reports no events close
enough outside the supported years to enter them via a civil timezone offset:
last 2000 event (new moon, Dec 25 17:22), next 2051 (perihelion, Jan 3 05:32).
The 2000 [lunar table](https://astropixels.com/ephemeris/phasescat/phases1901.html),
[apsides table](https://astropixels.com/ephemeris/perap/perap1901.html) and
[USNO seasons](https://aa.usno.navy.mil/api/seasons?year=2000) were reviewed
along with the main tables for these edge facts. This establishes nominal
calendar coverage, not the physical accuracy of predicted instants.

Supported CivilDate selections: day, month, quarter, year. Week/fiscal
selection adapters are deferred, not silently mapped to Gregorian years.

## Qualification

Run python3 Qualification/AstroCatalog/verify.py. This independently
reconstructs every data row from preserved source cells, verifies both
resource digests and each witness digest, checks real Gregorian coordinates,
all 50 annual sequences, total cardinalities and reasonable lunar spacing.
Independent external-provider comparisons:

| Source year | Compared | Equal minute | AstroPixels +1 minute | Different reported day |
|---|---:|---:|---:|---:|
| 2025 | 55 | 48 | 7 | 0 |
| 2026 | 56 | 38 | 18 | 0 |
| Total | 111 | 86 | 25 | 0 |

Neither provider is ground-truth observation. No provider comparison has
been performed for the other 48 years. The Swift tests cover resource
integrity, all source years, cross-year projection, localized midnight
crossing, period queries and unsupported semantics. Both release and debug
CI are required before promotion.

## Refresh and future waves

This is a fixed, reviewable snapshot. A future extension or source correction
must regenerate from documented witnesses, independently compare, revise
the version and digests, and rerun qualification. No automatic refresh or
silent extrapolation. Sidereal reference convention metadata and Unicode
semantic selectors from prior waves remain intact; actual constellation
and zodiac transition catalogs, font qualification and visual specimens
are separate future waves, not implied by this dataset.
