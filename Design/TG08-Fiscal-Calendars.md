# TG08 — Gregorian fiscal periodization

Status: implementation and qualification candidate, stacked on TG07.

## Semantic contract

- `FiscalCalendar(startMonth:)` defines only a Gregorian month-aligned year
  boundary (1–12), not a new CivilDate calendar system. No assumed jurisdiction,
  organization, week start, locale or time zone.
- `FiscalYear` identifies the actual Gregorian start year and start month.
  `FiscalYearNaming.startYear/endYear` is separate and explicit during labeled
  admission or display. January starts have the same start/end label.
  For an April start, FY2027 (end-year naming) and FY2026 (start-year naming)
  identify precisely the same April 2026–March 2027 year.
- `FiscalQuarter` and `FiscalHalfYear` have validated relative 1-based indices
  in their parent year. `FiscalPeriod` projects to ordered CivilDate month
  granules. The complete fiscal year must fit the existing 1600–9999 civil
  domain, even if a subset would fit. No overflow or implicit normalization.
- `CalendarBridge.coverage(of: FiscalPeriod)` gives inclusive first/last days
  and exact day count using existing Foundation calculations. This is not a
  fixed 365-day year or an elapsed SI duration. A leap day belongs to exactly
  one quarter and half-year.
- `FiscalCalendar.year(containing:)` and `period(containing:)` admit a day
  anchor only. No implicit month/year-to-day conversion.

## Visual contract

Three fiscal context variants: quarter, half-year, year. Per Catalogue/R2/audit.md,
fiscal periodization must not duplicate profile IDs. The 31-profile catalogue
remains unchanged. All reuse MonthFacetProjection, MonthFacetLayout, MonthFacetRenderer and the
existing MonthComponents. No new geometry, colors, fonts, or styling tokens.
Existing structure/highlight/annotation modes and clipping rules apply.
All fiscal month labels include the actual Gregorian year, even within a
single civil year; this disambiguates FY labels on static exports. The
presentation title uses neutral invariant compact FY/Q/H codes for now;
application-specific localized fiscal vocabulary remains a separate resource
localization decision. Locale controls calendar text and explicit display
week start only; the four TG07 locale candidates are exercised.

Scene carries an optional typed FiscalSceneIdentity. SVG root gains seven
fiscal metadata attributes (start month, canonical start/end years, naming,
label year, kind and relative index), while every date/month anchor remains
Gregorian. Nonfiscal output adds no metadata and must preserve TG05 exact
decoded-pixel references and TG06/TG07 qualification. The new MonthFacetPeriod case is additive to the pre-release API;
exhaustive consumers may need to handle it. MonthFacetProfile remains unchanged.

## Qualification

Tests cover all twelve starting months, validated boundaries, January labeling,
cross-year and leap-day membership, 1900/2000 century leap rules, quarter and
half partitions, naming-invariant periods, independent locale coverage,
unchanged Gregorian metadata, all three fiscal context variants and stable day
geometry. 50 native cases: 45 context × mode × theme combinations plus five
edge fixtures (October/start label, January/end label, December/French leap
crossing, July/Sunday override, paired fiscal naming). Renderer emits exact
date anchors; independent Python Gregorian fixture checker validates the
metadata, labels, layout, glyph paths, contrast, ranges, annotations and
raster dimensions; naming-pair witness compares the entire non-title scene.
Same-run deterministic replay and old TG05–TG07 CI gates are mandatory.

No retail 4-4-5, 4-5-4, 53-week year, last-weekday close, holiday/business-day
rules, or statutory/financial-reporting compliance is claimed. These require
separate policies; no locale silently selects a corporate fiscal year.
Physical print, broad localization and accessibility still need review.
