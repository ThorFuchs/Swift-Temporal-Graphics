# Gold Standard Design Atlas — A0 contract

Status: reference design candidate, not an accepted rendering baseline.

## Token architecture

Use typed foundation values (space, stroke, radius, typography, finite layout budgets), semantic theme roles (paper, ink, muted, rule, accent, accentSoft, warm, secondary, missing), and element contracts. Geometry and temporal meaning are independent of themes. Reference units are SVG user units, not an implicit print-DPI contract. Production physical-unit mapping and font closure need qualification.

Five themes: editorial serif, modernist, botanical, midnight and monochrome. Fonts are family requests only; no font binary is included. Rendering may differ with available fonts. Measure the actual resolved font and reject unsupported or infeasible layouts in production.

The token hierarchy is inspired by the [Design Tokens Community Group Format Module 2025.10](https://www.w3.org/community/reports/design-tokens/CG-FINAL-format-20251028/). The current native-oriented JSON is **not** a DTCG-conforming exchange file. An explicit DTCG adapter may later translate supported properties and units.

## Gold standard gates

1. Semantic: complete valid units, explicit calendar/periodization, independent display context, no phantom dates, no invented precision, no hidden now.
2. Layout: stable compact geometry, consistent alignment, content body fit, bounded annotation regions, no clipping or omitted meaning.
3. Typography: measured glyphs, tabular figures where appropriate, clear hierarchy, actual legibility at final export size; qualify RTL and locale independently.
4. Appearance: semantic colors, contrast, restrained lines and spacing, coherent design across the four modes. Distinguish missing from zero through a redundant mark. Color must not be the only semantic channel for critical information; validate grayscale and print.
5. Export: static SVG without scripts, callbacks, external resources or UI controls; qualify native vector output, PDF and PNG separately. Preserve accessibility descriptions and provenance as supported.
6. Reproducibility: version inputs, tokens, fonts and expected outputs; inspect actual raster renders on named backends. Reference SVGs remain proposals until reviewed and promoted.

A0 covers each of the 31 R2 geometry profiles with at least one original design specimen. It does not cover every admitted mode, combination, locale, calendar system, page size or error condition. The 24 semantic R2 qualification cases remain not-run. Numeric role contrast checks use an sRGB luminance ratio of at least 4.5:1 for ink, muted and accent on paper only; this does not certify complete accessibility or any actual raster output.
