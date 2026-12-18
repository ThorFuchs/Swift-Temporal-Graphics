# Historical R0 — editorial extraction spike

2026-12-16 · Issue #13 · research evidence only · **not a shipping preset**

## Decision

**GO for a compact, curated, deterministic offline annotation bank. HOLD for product admission.** The spike changes no Swift target, package resources, renderers, calendar geometry, or normal CI networking. Python standard-library tooling is build-time only.

Use the English and German Wikipedia Wikifeeds `events` feed for discovery, then independently check the meaning/date of one specific historical event against a dated institutional source and structured Wikidata statements where available. Do not copy feed prose, page extracts, or images. Keep the raw response cache outside the repository. Wikidata structured facts are CC0; independently written captions are not licensed by Wikidata. Product redistribution/review remains a separate gate.

References: [Wikifeeds (experimental)](https://www.mediawiki.org/wiki/Wikifeeds), [Wikidata data access](https://www.wikidata.org/wiki/Wikidata:Data_access), [Wikidata licensing](https://www.wikidata.org/wiki/Wikidata:Licensing). Review underlying sources as listed in the individual editorial records.

## Live observation

12 English days (one per month; deliberately selected, not statistically representative) and 4 German overlap days, including Feb 29. All 16 HTTP requests returned valid event arrays.

| Measure | EN | DE |
|---|---:|---:|
| Feed days | 12 | 4 |
| Event entries (not distinct across languages) | 776 | 234 |
| Calendar-scope entries (Gregorian date syntactically valid, 1600+) | 666 | 206 |
| Scope entries with at least one linked QID | 666 | 206 |
| Scope entries with at least one article URL | 666 | 206 |
| Raw feed payload bytes | 6,180,603 | 1,971,124 |

Feed total: 8,151,727 bytes, not a catalog-size estimate. Each linked QID is only a candidate, not an asserted event identity. The German feed is not a direct translation of the English feed. For Feb 29, only 23 year/QID pairs overlap between 110 EN and 111 DE pairs (one entry may link several entities; **not** event-overlap counts). See feed evidence for each day, URL, retrieval time, raw SHA-256, page structure and overlap counts. Raw copyrighted feed texts are deliberately not committed.

## Editorial sample

11 deliberately chosen candidates in four categories (science, technology/invention, space exploration, arts/culture), manually checked institutional source links, EN/DE original factual captions. This is intentionally a small proof, not daily coverage or a representative cultural distribution.

- **5 strict candidates, 4 distinct month-days**: one unique exact, unqualified day-precision Gregorian date statement with the matching event semantics, both Wikipedia sitelinks, dated institutional corroboration. Strict does not mean release approved.
- **10 preview candidates, 8 distinct month-days**: primary-corroborated facts, including the 5 above and 5 held by the strict gate. Preview is a separate research specimen, never silently promoted. German caption with missing DE article explicitly links to the EN article. Date basis is institutional reported date at day granularity, not a converted instant.
- **1 excluded even from preview**: RAMAC; competing announcement/shipment date meanings and sources require further investigation.

Critical source findings:
- Viking 1 actual feed QID is **Q210199** (correcting issue #13's earlier unverified QID). Its mission entity has no P620 statement; NASA independently confirms Mars lander touchdown on 1976-07-20.
- Apollo 11 (Q43653) has P620 = 1969-07-24 (Earth return), not 1969-07-20 lunar touchdown. Never confuse the two.
- IAU definition Q2361306 P577 exactly matches 2006-08-24, verified against the dated IAU release, but a dedicated German sitelink was missing. Preview link language is explicitly EN; strict excludes it.
- Sputnik 1 P619 and Wright Flyer P606 have the expected date, but qualifiers are present. Strict excludes them pending per-property semantic review, though institutions confirm their dates.
- RAMAC Q980941 P577 gives 1956-09-14, whereas feed discovery suggested 1956-09-13 and museums describe shipment differently. No automatic date substitution.

## Measured footprint

| Data | Actual bytes | gzip bytes | Dates |
|---|---:|---:|---:|
| Strict sample | 2,091 | 740 | 4 |
| Preview sample | 4,106 | 1,293 | 8 |
| Separate editorial evidence | 10,968 | — | — |

Bilingual compact JSON with 366 × 3 entries, using this preview sample's average record size, estimates **450,839 bytes** (~440 KiB), excluding separate provenance; not a measured full-year catalog. Keeping provenance out of display payload leaves room for longer captions/other categories. No year-specific duplication; apply the selector at query time.

## Specimen selection

Preview only:
- 2026-07-20, exact 50: Viking 1 (NASA).
- 2026-08-24, exact 20: IAU new planet definition (IAU; article fallback EN).
- 2028-02-29, exact 88: Hattie McDaniel (Academy).
- 2026-07-20, exact 20: empty, not an approximation.
- Explicit category order, then editorial tier, then milestone order, then stable ID. A date before the event never produces an anniversary; Feb 29 is not silently projected to Feb 28. No randomization, auto-generated caption, clipping, or runtime networking.

## Reproduction

From repo root:
```sh
cd Qualification/HistoricalR0
python3 -B test_spike.py
# explicit, bounded live sample, not part of Swift CI:
python3 -B probe.py --live --cache /tmp/historical-r0-cache --output /tmp/feed-evidence.json
python3 -B extract.py --live --cache /tmp/historical-r0-cache --output /tmp/historical-r0-preview
# repeat against locally cached raw bytes; omitting --live prevents network access:
python3 -B probe.py --cache /tmp/historical-r0-cache --output /tmp/feed-evidence.json
python3 -B extract.py --cache /tmp/historical-r0-cache --output /tmp/historical-r0-preview
```
Live data may change. The original source SHA-256 hashes and revision IDs are recorded, but full raw cache is intentionally not tracked; exact raw-source replay requires preserving that external cache. Frozen tests operate on compact evidence without network. Original run: 16/16 feeds, one Wikidata bulk request for 11 entities, 10/10 offline tests, two cached extractions byte-identical across five generated files.

## Next gate

Expand coverage and diversity in small review batches with source-semantic adjudication; define which qualifiers and alternative authoritative event sources are admitted and separately decide explicit language fallback. Do not routinely download the full year from an experimental endpoint; responsible caching and access limits apply. Obtain review/rights approval, then add a small optional Swift preset (CivilDate and existing annotation/caption hosts; no new renderer). Qualify fonts, ink bounds, token styling and accessibility against actual day/month specimens. Do not ship either spike catalog as-is.
