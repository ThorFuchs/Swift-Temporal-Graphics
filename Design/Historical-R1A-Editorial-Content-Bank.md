# Historical R1A — editorial content bank, first complete seven-day batch

2026-12-16 · Issue #13 · stacked on Historical R0 (#14) · **RESEARCH ONLY**

## Decision

GO for the rolling editorial pipeline; HOLD for production integration/public redistribution. First complete calendar segment: January 1–7, three original bilingual factual entries for each day, not three yearly copies. The target bank is 366 × 3 = 1,098 entries, not a promise of uniform global cultural significance. Every future batch can fail closed or leave gaps rather than padding weak content.

No Swift package target, renderer, production resources, geometry or CI networking changed. This wave implements and validates content extraction/bank assembly, not the eventual Swift annotation adapter.

## Actual acquisition

- 7 English Wikifeeds `events` responses, 6 newly fetched and one pre-existing digest-checked R0 cache response.
- 396 observed entries; 358 syntactically valid dates from 1600 onward.
- 3,156,735 raw feed bytes, no raw source prose/images stored in git.
- One Wikidata `wbgetentities` request for 21 selected entities; 1,759,094 bytes. Query, source hashes and revisions frozen in evidence. QIDs anchor linked articles, not necessarily event entities.
- One institutionally verified source per entry, checked manually during this research pass; independent dated source semantics in review. English and German captions are independently authored. One new missing German article (Saima) falls back to English with explicit link-language metadata, never machine-translated source text.

## Result

| Calendar day | Entries | Selected events |
|---|---:|---|
| Jan 1 | 3 | Ceres discovery; Frankenstein first-edition publication notice; ARPANET TCP/IP switch |
| Jan 2 | 3 | water admitted to Chicago canal; Luna 1 launch; Stardust Wild 2 flyby |
| Jan 3 | 3 | Brooklyn Bridge construction start; Apple Computer incorporation; Chang'e 4 landing |
| Jan 4 | 3 | Saima first issue; Spirit Mars landing (UTC); Burj Khalifa inauguration |
| Jan 5 | 3 | Palais Garnier inauguration; Golden Gate Bridge construction start; Eris identification |
| Jan 6 | 3 | Bach BWV 65 premiere; Speedwell telegraph demonstration; Wegener lecture |
| Jan 7 | 3 | Galileo begins Jupiter observations; Channel balloon crossing; Marian Anderson's Met debut |

All seven proposed categories are represented. New batch comprises 21 entries, combined R0 + R1A bank comprises **31** across 15 of 366 month/day slots (7 complete three-entry slots). Space exploration still has comparatively high representation in the accumulated bank because R0 was deliberately space-heavy. Broader geographic and cultural balance remains an editorial objective, not yet established.

## Source evidence classifications

- 6 strict candidates: single exact unqualified Wikidata date with matching property semantics, dated institution corroboration, localized links.
- 13 institutional-date candidates: independent institution confirms the exact occurrence; no directly admitted event-specific date or no unique unqualified claim. Broad QID cannot be used to infer e.g. company incorporation from inception.
- 2 explicitly adjudicated institutional-date candidates: competing exact Wikidata date is pinned by statement ID and value; the competing source/date and specific reasoning are separately recorded.
- All entries in this bank are **research-only** (including strict candidates). A changed/new competing claim blocks admission pending fresh review.

Specific adjudications:
- **Frankenstein**: Wikidata contains a preferred January 1 and another March 11, 1818 publication date. [Shelley-Godwin Archive critical chronology](https://shelleygodwinarchive.org/contents/frankenstein/frankenstein-chronology/) analyzes contemporary notices and correspondence, including an advertisement that day stating the edition was published. Caption specifically describes that dated notice. Not strict.
- **Eris**: Wikidata P575 records October 21, 2003. [NASA](https://science.nasa.gov/dwarf-planets/eris/) distinguishes exposure date from identification in 2005. Caption specifies identification in older survey images; not strict.
- **Spirit**: [NASA UTC mission table](https://science.nasa.gov/planetary-science/programs/radioisotope-power-systems/missions/) places landing on January 4 UTC (January 3 PST); explicit UTC date basis in data and caption, no conversion of historical civil dates.

The editorial pipeline may admit a research preview with an independently corroborated event-specific source when Wikidata's direct property is absent/too broad. This is a deliberate refinement of R0's strict gate, not a silent weakening or production admission. In a release review, independent reviewer and rights owner must approve the chosen source path, explicit conflicts, caption language and licensing.

## Footprint and deterministic selector

| Payload | Actual |
|---|---:|
| R1A batch compact JSON | 9,237 bytes |
| Combined 31-entry bank JSON | 13,341 bytes |
| Combined gzip JSON | 3,655 bytes |
| Extrapolated bilingual 1,098-entry JSON | 472,530 bytes (~461 KiB) |

The last number uses observed mean bytes per event; not measured comprehensive coverage. Larger evidence files are separate from speculative runtime payload. Coverage manifest contains all 366 month/day slots including zeroes. Examples: Jan 3, 2027, exact 50 returns Apple incorporation; Jan 5, 2026, category artsCulture returns Palais Garnier; Jan 8 remains empty.

## Reproduction and bounded extension

From repo root:
```sh
cd Qualification/HistoricalR1
python3 -B test_bank.py
python3 -B ../HistoricalR0/test_spike.py
# explicit opt-in, maximum seven consecutive dates, verified existing cache reused:
python3 -B discover.py --live --cache /tmp/historical-r0-cache --out /tmp/next-discovery.json --start 01-08 --days 7
# Author and verify a next-review.json manually, then:
python3 -B build_bank.py --live --cache /tmp/historical-r0-cache --out /tmp/next-bank \
  --batch-key r1b-jan08-14 --review next-review.json --discovery /tmp/next-discovery.json \
  --prior-bank bank-preview.json --prior-evidence batch-evidence.json
```
For the current batch, run `discover.py` and `build_bank.py` without `--live` with the original local cache; byte-exact replay of five output files was observed twice. Original raw caches are external, not tracked, so a fresh live fetch is a new revision, not the same source replay. Offline tests rely only on the committed compact evidence and R0 snapshots. 10/10 R1A tests and 10/10 R0 tests passed locally. No continuous scraping, no runtime API, no copied Wikipedia prose or image redistribution.

## Remaining work

Proceed week by week; explicitly track coverage, editorial diversity and all conflicts. Avoid artificial padding; use curated authoritative sources where direct claims are unavailable. Complete independent content/rights review before production data admission. Then expose a small optional Swift preset with stable IDs, CivilDate, localized captions and source link language metadata, and validate actual rendered text, accessibility, light/dark themes and no effect when disabled. This bank does not claim release readiness or full-year coverage.
