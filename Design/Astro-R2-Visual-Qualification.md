# Astro R2 — reviewed visual reference v1

## Decision and scope

2026-12-16: accept the reviewed native renderings as the regression reference
for the initial annual matrix and monthly agenda. This is a fixed-layout
reference, not a claim of responsive, accessibility, print-size, historical,
or comprehensive locale qualification. No production Swift or catalog data
changes were needed for the reference admission.

Evidence: [macOS and Linux qualification run 49778585610](https://github.com/ThorFuchs/Swift-Temporal-Graphics/actions/runs/49778585610),
[native artifact 16987319456](https://github.com/ThorFuchs/Swift-Temporal-Graphics/actions/runs/49778585610/artifacts/16987319456).
The artifact was downloaded and its ZIP SHA-256 verified before review:

`11e4c4e08f5c683fd252900085c3eeed9e9f1a4b6aa6e53018ef08a0ec0b57af`

Source commit: `9db39d906346cedae4a297d43d7bc4d98079daae`.
Source tree: `3780ba36acc7088b055b92a60d9672e92dac943a`.
Native macOS job: 153355568045. Linux job: 153355568704.
Both jobs completed successfully. The native job passed symbol-font admission,
native outline replay, geometry and independent rasterization. The same
macOS job passed the TG05 locked raster-backend gate before R2 rasterization.

## Visual review

Reviewed all fourteen native PNGs in contact sheets, with the original
outline/geometry verifier independently replayed on the extracted SVGs.

| Family | Specimens | Review |
| --- | --- | --- |
| Annual (1344 × 876) | Editorial, Modernist, Botanical, Midnight, Monochrome | Consistent six-track grid, clear month alignment; five-event lunar rows and two-entry IAU rows fit; no visible clipping. |
| Annual localized | German / Midnight, Europe/Berlin | German headings and long zodiac labels fit; localized day projection remains explicit. |
| IAU agenda (720 × 580) | Editorial, Modernist, Botanical, Midnight, Monochrome | Stable event hierarchy, clear source-time labels; canonical Sco and Oph abbreviations are distinct from zodiac glyphs. |
| Tropical agenda | German / Europe/Berlin | Multiple events on the 21st remain separate; full moon projected to June 30 while the source label reads June 29 23:57 UT/GMT. |
| Lahiri agenda | French / source dates | Localized text and source-time scale fit; glyphs are consistently aligned. |
| Fagan/Bradley agenda | US English / America/Los_Angeles | January 14 local date correctly remains distinct from January 15 source minute; January 25 quarter likewise differs from January 26 source date. |

All annual specimens have 105 event marks (86 symbol outlines); all agendas
have six marks (four IAU or five zodiac symbol outlines). Both theme families
retain a restrained calendar/grid aesthetic without astrology-specific
decorative icons. The 16 admitted monochrome Unicode base scalars are the
same in every theme. The moon symbols are symbolic foreground shapes, not a
photorealistic depiction of illuminated area; light/dark palette inversion
is intentional. The agenda has explicit phase labels; an expanded annual
phase key and more generous annual footer whitespace are possible later
layout refinements, not part of this fixed reference. No small-screen
readability or language beyond en-GB, en-US, de-DE and fr-FR is inferred.

## Regression contract

`Qualification/AstroR2/reviewed-reference.json` binds source provenance, the
exact manifest bytes, all fourteen outlined SVG byte hashes, canvas
dimensions and the SHA-256 of width/height-prefixed, decoded RGBA pixels.
PNG container compression and auxiliary metadata are not hashed. The same
strict PNG decoder already used for TG05 is reused. The backend fingerprint
is inherited from the passing TG05 gate in the same source job; future
R2 runs record their own `raster-backend.txt`.

CI performs the same independent font/geometry checks and deterministic
SVG replay first, then rasterizes, verifies the full reference census and
fails on any backend, manifest, SVG or decoded-pixel drift. The reference
verifier is read-only. Changes require explicit requalification; no
automatic regeneration or tolerance is enabled. CI continues uploading
candidate evidence on a visual-gate failure for investigation.

## Release boundary

This decision covers the visual evidence only. PR #10 remains draft,
stacked on PR #9. Public redistribution of R1C data was on hold at that time;
the rights review in Astro-R1C-Solar-Ingress.md closed it on 2026-12-24. No release, merge, or broader calendar admission
is authorized by the visual reference.
