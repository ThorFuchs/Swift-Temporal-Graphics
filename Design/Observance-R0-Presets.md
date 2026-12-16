# Observance R0 — optional calendar data presets

Status: pilot implementation candidate, 2027 only. No new R2 geometry ID.
A calendar preset supplies civil-date anchors and event labels. It does not
choose a calendar, change cell positions, create events, query a system
calendar or decide whether a person is legally entitled to leave.

## Source discovery (2026-12-16)

- [Python Holidays](https://github.com/vacanza/holidays): MIT code, about 250
  country/territory codes advertised; promising offline generation tool,
  not a Swift dependency. Pin exact source release and audit output rights,
  coverage, languages, observed rules and historical validity per jurisdiction.
- [OpenHolidays](https://www.openholidaysapi.org/en/faq/):
  [raw data](https://github.com/openpotato/openholidaysapi.data), ODbL 1.0.
  Excellent regional/school-holiday candidate; maintain as separate database
  with attribution and applicable share-alike obligations; no Apache relicence.
- [Nager.Date](https://github.com/nager/Nager.Date): broad coverage, public API;
  offline current NuGet/Docker distribution requires license key. Do not assume
  code license equals API data redistribution rights. Reference only for now.
- [GOV.UK](https://www.gov.uk/bank-holidays),
  [API](https://www.gov.uk/bank-holidays.json),
  [reuse](https://www.gov.uk/help/reuse-govuk-content): explicit regional
  official dates, OGL v3, retain attribution.
- [Deutsche Bundesbank 2027](https://www.bundesbank.de/de/aufgaben/unbarer-zahlungsverkehr/target/feiertagskalender-2027-749314),
  [reuse terms](https://www.bundesbank.de/de/startseite/benutzerhinweise/nutzungsbedingungen-fuer-den-allgemeinen-gebrauch-der-website-763554),
  [Bavaria FTG Art. 1](https://www.gesetze-bayern.de/Content/Document/BayFTG/true):
  nationwide and regional facts. Do not mistake TARGET closure dates,
  bank-only closure dates, or municipal holidays for nationwide holidays.
- [US OPM](https://www.opm.gov/policy-data-oversight/pay-leave/federal-holidays/):
  federal employee dates, including substitute days, not universal paid leave.
- [International Nameday API](https://nameday.abalin.net/) and
  [Onomaverse name-day data](https://onomaverse.com/et/datasets/name-days)
  are discovery candidates only; source-specific rights, tradition, data
  completeness and version need review. The latter advertises CC BY 4.0.
  [University of Helsinki](https://almanakka.helsinki.fi/en/name-days/copyright-to-name-days/)
  explicitly restricts reuse of its current name lists; no bulk vendoring.
  Finland has several separate name-day calendars and revisions.
  Name days remain a planned category, not bundled, with explicit tradition
  and leap-day policy required. Do not infer tradition from locale/country.

## Pilot data and attribution

One versioned annual snapshot, as-of 2026-12-16, 48 scoped event records:
DE national (9), Bavaria statewide including national (12), England/Wales
(8), Scotland (9), Northern Ireland (10). Common events can occur in more
than one preset; count is not unique worldwide holidays.

Government-published dates are transcribed into civil-day records, not
archived original HTTP bytes. Source labels and observed/substitute dates are
preserved as factual information. UK dates and substitute markers checked
against the three published 2027 tables. DE dates checked against nationwide
and state entries of the 2027 Bundesbank table and Bavaria FTG Art. 1.
Municipal applicability (Assumption Day and Augsburg Peace Festival) is
explicitly outside the Bavaria-wide preset. No blanket German regional claim.
Source-specific terms travel with the data; no claim that third-party data
is Apache-2.0. GOV.UK information: OGL v3; attribution as in the snapshot.
Quelle: Deutsche Bundesbank; no original PDF artwork or third-party code
bundled. Snapshot is not an immutable legal promise for 2027.

## Architecture / public surface

Optional TemporalCalendarPresets product depends only on TemporalCore.
Source, scope, coverage, category, language, revision/as-of, local CivilDate,
and nominal day for substitute records remain explicit. Unknown preset/year
fails rather than silently falling back to no holidays. A country-wide
preset and a complete region preset are alternatives, not auto-unioned.
ISO 3166-1 country and ISO 3166-2 subdivisions are independent of display locale.
No time zone conversion for all-day observances. No automatic location inference.

R0 adapter returns day-anchored event lists. Existing MonthContentMode
.annotation accepts an explicit mapping to a marker; .highlight accepts
a set of days. Author supplies accompanying legend/attribution, retains
the original entries for named content. A named folio needs its own
measured label qualification; no promise of automatic label fitting.
Use existing bounded capacity and fail on overflow. No combined mode
admission or change to geometry, tokens, renderer or existing goldens.

Proposed hosts: compact month, week, year/facets and linear day grids
for highlight/markers; spacious day/week/month folios and chronological
lists for names. These are candidates pending host implementation and
qualification; only existing month-grid marker integration is tested in R0.
School holidays are inclusive civil-date ranges, not allocations.
Name days are a separate tradition/version namespace, not legal holidays.

## Future data refresh

Prefer a rolling 5-year published window (e.g. 2 historical, current and 2
future years) where available; distinguish published from estimated,
tentative and unsupported. A generator may produce additional years,
but predictions must be explicitly labelled and must not silently become
official data. Retain immutable versions, source/license manifests and
SHA-256; revalidate before publishing new releases. Compare jurisdictional
dates, substitute rules, regional exceptions, collision handling, missing
coverage, source names and actual font repertoire. Admit new countries
incrementally; never silently translate labels or require external API at
runtime. No new diagram types, calendar systems, scheduling or UI.
