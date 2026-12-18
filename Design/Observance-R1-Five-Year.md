# Observance R1 — bounded five-year edition

Candidate edition 2024–2028, as of 2026-12-16. 7 explicit presets, 35
annual slices, 351 records. No dynamic rolling clock or network runtime.
R0 API and original resource are preserved. No new diagram geometry, font
or design tokens. Integrate with later TG branches only after their own
qualification; this stack is intentionally based on R0.

## Scope and evidence

Published schedules: GOV.UK England/Wales, Scotland and Northern Ireland;
US OPM regular Monday-Friday federal employee holidays under 5 USC 6103(a).
The US preset is not a national all-employer calendar. DC-only inauguration
and ad hoc executive-office closures are excluded. Observed civil-day year
is canonical: 2028 New Year's Day is recorded on 2027-12-31 with nominal
2028-01-01. GOV.UK's 2026 Scottish World Cup bank holiday on June 15 is
explicitly retained. UK local public holidays are not implied.

- https://www.gov.uk/bank-holidays?v=em (past and upcoming year tables)
- https://www.gov.scot/publications/bank-holidays/pages/past-bank-holidays/
- https://www.gov.uk/help/reuse-govuk-content (OGL v3)
- https://www.opm.gov/policy-data-oversight/pay-leave/federal-holidays/
- https://uscode.house.gov/us/usc/119-124/t5/s6103/

Rule projections: German nationwide nine holidays; Bavaria statewide twelve
(no municipality-dependent additions), France common statutory eleven.
These are independently calculated Gregorian calendar facts under current
rules, not historical legal audits or guarantees of future government
decisions. Even historical projections remain labelled ruleProjection.
Easter offsets are verified by a second computus implementation.
French 2024/25 date sets also match the government API. 2026–28 API
responses were unavailable through the research interface; no claim of
full API comparison. Same statutory rule set is used for all five years.

- https://www.gesetze-bayern.de/Content/Document/BayFTG-1
- https://bafin.de/SharedDocs/Standardartikel/DE/kalender_handelstage.html
- https://www.legifrance.gouv.fr/codes/article_lc/LEGIARTI000006902611
- https://www.data.gouv.fr/datasets/jours-feries-en-france
- https://calendrier.api.gouv.fr/jours-feries/metropole/2024.json
- https://calendrier.api.gouv.fr/jours-feries/metropole/2025.json

The published UK/US dates are transcriptions, not archived HTTP bytes.
Source attribution travels with every record. Source-specific rights are
not replaced by the package license. R1 is not a compliance or leave
entitlement service. No public release admission is asserted.

## API

CalendarPresetSeries.bundled() loads the five pinned local snapshots.
events(presetID:in:admission:) and annotations(...) preserve source,
revision, as-of, basis, category and observed/nominal civil identity.
Default is publishedOnly; rule-derived presets require explicit
includeRuleProjections. Unknown/out-of-coverage requests fail atomically,
including ranges crossing year boundaries. No locale-to-country inference,
implicit union of country/region presets, or silent missing-data fallback.
The existing R0 CalendarPresetCatalog.bundled() stays a historical pilot;
its provenance basis is legacyPilot.

The annual snapshot series is frozen in Git. Its next edition requires an
explicit refresh and source review. No automatic import or self-updating
goldens. Qualification verifies the 35 slices and original 2027 events,
not all potential exceptions in every jurisdiction. Native annotation
and source-label design integration beyond R0's month test, broader
country coverage, name-day traditions, school holiday intervals and
independent licensing review remain future admissions.
