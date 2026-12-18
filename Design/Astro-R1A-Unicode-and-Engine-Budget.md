# Astro R1A — Unicode vocabulary and measured computation budget

Scope: additive identity/presentation metadata only. No astronomical calculation,
font addition, emoji image bundle, graphics token change, runtime dependency,
real-time network requirement or engine admission. R0 remains the qualified source
of calendar facts. The default civil calendar remains Gregorian.

## Unicode 17.0 reference policy

Sources (public normative character identities and registered variation sequences):
- https://www.unicode.org/Public/17.0.0/ucd/emoji/emoji-variation-sequences.txt
- https://www.unicode.org/Public/17.0.0/charts/PDF/U2600.pdf
- https://www.unicode.org/Public/17.0.0/charts/PDF/U25A0.pdf
- https://www.unicode.org/charts/PDF/U1F300.pdf
  (names and cross-references for the stable moon scalars).

All 12 zodiac identities U+2648–U+2653 and Ophiuchus U+26CE have both
registered text (U+FE0E) and emoji (U+FE0F) variation sequences. The eight
moon pictographs are U+1F311–U+1F318. Of these eight *only U+1F315*
has both registered variations in Unicode 17.0. Do not insert variation
selectors on the other seven. The principal moon events also have conventional
geometric text alternatives: new U+25CF, first quarter U+25D0, full U+25CB,
last quarter U+25D1. No fabricated monochrome alternatives for the intermediate
four shapes. These are schematic phase labels, not observed local orientation.
No astronomical classification into intermediate lunar phases is computed.

The 12 equal zodiac sectors and 88 IAU constellations remain separate.
The 13 conventional solar-path constellations can request associated zodiac
sign symbols (including Ophiuchus). Those are not official IAU glyphs. The
canonical IAU abbreviation remains available for every constellation. No
localized strings, glyph outlines, vector icons or emoji assets are imported.

A standardized text sequence requests text presentation, but cannot guarantee
a platform has a monochrome glyph, the outline shape, or matching metrics.
The locked Noto Sans and Noto Serif 2.004 assets presently cover **0/25**
base scalars in the admitted repertoire, as independently measured against
both locked SHA256 font files. `Qualification/AstroUnicode/audit_fonts.py`
reads TrueType Unicode cmap formats 4 and 12; it validates bytes and reports
coverage, not shaped glyph admission. CoreText's existing fail-closed font
policy is unchanged. Before visual use, qualify one pinned, appropriately
licensed symbol face (Noto Sans Symbols / Symbols2 candidates); verify its
coverage, variations, actual shaped glyph IDs/outline paths, metric and dark
theme behavior, and integrate via a distinct symbol-role token. No silent
Apple Color Emoji or other system fallback; do not modify TG05 goldens.

## Engine census — 2026-12-16

Pinned production source releases only; physical LF counts including comments,
blank lines and numeric tables; no tests, documentation, examples or build
outputs. Byte totals from remote Git tree blob metadata; source UTF-8 byte
counts checked against each source file when measuring. Resource bytes are
reported separately, not conflated with compiled binary footprint.

| Project | Pinned release commit | Scope counted | Lines | Source bytes | Runtime-resource notes |
|---|---|---|---:|---:|---|
| [Astronomy Engine v2.1.19](https://github.com/cosinekitty/astronomy/tree/v2.1.19) | 61dc07020aaa6885d2c7f688a4d82beaf6edb9ef | source/c/astronomy.c + .h | 14,489 | 545,154 | model tables in source |
| [AstronomyKit 5.0.0](https://github.com/heirloomlogic/AstronomyKit/tree/5.0.0) | 2daed9e67da957454f5e3d32fbb8aacba29a29c2 | Sources/**/*.swift (51 files) | 15,577 | 576,669 | in-source model tables; non-Swift files in Sources are DocC |
| [SwiftAstro 0.0.12](https://github.com/ncke/SwiftAstro/tree/0.0.12) | 9c69fa8cef2d820bb46e4fa83a6487734b973f3a | Sources/**/*.swift (29 files) | 3,249 | 97,801 | 6,953,507 bytes packaged catalog / VSOP87 resources |
| [TinyMoon 3.0.1](https://github.com/mannylopez/TinyMoon/tree/3.0.1) | 521310a2ff995dd724bbc6e66a094e60f6dc1724 | Sources/**/*.swift (6 files) | 799 | 31,813 | no non-Swift Sources files |

Astronomy Engine source bytes: 481,221 C / 63,933 header; LF counts 13,058
and 1,431. It has a published MIT license. AstronomyKit is a substantial
native Swift port, not a smaller underlying numerical model. Both full engines
include planetary calculations and other capabilities beyond calendaring.
SwiftAstro has a smaller codebase but its complete package bundles star
catalogs and VSOP87 files and its documented surface centers on positions.
TinyMoon offers date-to-phase estimates and illumination; its named exact
phase API is a classification of a supplied moment (fraction bands), not a
validated annual event-time provider for all required phenomena. Its narrow
scope is attractive for display but it is not admitted for precision events.
These are inspection results, not measured build sizes or independently
validated numerical accuracies.

## Proposed budget and progression (discussion gate, not a guarantee)

R0 production Astronomy code: 565 physical Swift lines. R1A adds 134 lines
of production Swift metadata. Zero new dependencies.

1. For the calendar/event use case, prefer caller-supplied, hash-verified annual
   reference snapshots; keep their original scale/precision and qualification.
   The 2026 transcribed fixture pair is 6,850 bytes of JSON, excluding
   manifest. A 51-year catalog at this illustrative per-year size would be
   about 349 kB before manifest/compression, not a claim that those years
   have already been retrieved or admitted. No engine needed at runtime for
   reference-event calendars.
2. Consider a separate narrow optional native Swift event computation provider:
   principal lunar quarters, equinoxes/solstices, Earth apsides only after
   independent reference qualification. A target budget of roughly 500–1,500
   physical lines including coefficients, with a design review before exceeding
   3,000, is a proposed engineering guardrail, not an implemented result.
   Separate time-scale and date-range/error semantics; exact TT/UT conversion
   must not be inferred. Compare algorithm source/license, explicit validity
   interval, numerical accuracy near day boundaries, storage, and independent
   USNO/JPL evidence (multiple years incl. leap years and extremes).
3. Use a larger established engine as an external qualification witness or
   optional separate integration only with explicit decision. Do not pull either
   14k+ engine into the base library or port it wholesale. There is no claim
   that a small event provider can supply IAU boundary positions, all 47
   sidereal transforms or ephemeris-grade coordinates. Evaluate those domains
   separately, with actual provider capabilities and pinned model provenance.

Gate: Unicode source-level identities tested now; font and visual admission
later. Computation remains on HOLD pending scope/budget and reference accuracy
review, not because the identifier registry depends on it.
