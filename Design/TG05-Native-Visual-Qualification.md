# TG05 — Native visual qualification V0

Status: implementation and independent qualification candidate, not reviewed goldens.

## Font lock F0

The A0 theme stacks resolve only to two repository-retained Noto 2.004 regular TTF
files, locked by SHA-256, byte length, version and PostScript identity in
`Sources/TemporalSVG/Fonts/font-lock.json`. Both files retain OFL 1.1 copyright
and license. No global installation or runtime network access. The strict
CoreText provider shapes actual glyph runs from these files. Fallback to a
different face/table set, missing outlines and RTL runs are refused; this is
not a general multilingual shaping admission. Default ASCII digit advances
are tested; no synthetic bold. Metrics enclose advance plus actual glyph ink
overhang; the same provider outlines the text as static SVG paths. Each
outlined label retains its semantic role, string as aria-label, date where
applicable, font provenance, origin and ink bounding box. The standard
text-based SVG API still exists, but is not part of F0 certification; outline
SVG is not editable/searchable as ordinary text and accessibility needs separate
assistive-technology validation.

## Profile refinement

Compact month-grid numbers are centered in existing cells, with fixed reserved
marker space and only the weekday rule; folio has bordered, rounded day panels
with leading-aligned headers. Date identity remains outside appearance. One
explicit input set of muted weekdays controls muted day numbers (the specimens
declare Saturday and Sunday, not a calendar-wide weekend inference).
Line budget is 1.5 times the role font size for day headers and body; same
geometry across appearance and modes. Folio permits up to two explicitly
provided non-empty single lines separated by LF, at the A0 caption scale;
empty body remains absent. No automatic wrap, truncation or arbitrary rich
text. Markers use dot, diamond and cross rather than color alone. Range bands
have visible outline, week-boundary splitting and geometry-independent anchor
marks. The R0 structural SVG remains static, without script or external assets.

A0 is a **design reference**, including decorative gallery header/footer and
font requests, not an accepted pixel oracle. The native document graphic has
a direct month/year heading, no gallery branding, no fabricated subtitle,
regular weight, and a continuous band for each range in place of A0's
individual selected-day patches. It uses exactly the A0 token file; no
retained A0 SVG or token is modified. Eight like-for-like A0 comparisons
check exact civil-date coverage and reference viewport: structure, annotation,
five highlight themes, folio content. They do not claim pixel identity.

## Executable matrix and gates

`swift run -c release temporal-specimens /path/to/empty/output` on macOS produces
35 specimens (3 grid modes + 4 folio modes, all 5 themes) and five explicit
edge cases: four/six-row months, leap February, Sunday-first, German A4-landscape
view. The German specimen localizes labels; content words remain the supplied
English fixtures. The 800×480 grid and 800×590 folio reproduce the A0 size.
The print specimen uses 297×210 mm at 96 design units/inch (72 PDF points/inch).

Independent Python qualification checks the file/hash census, anchor identity,
actual glyph Bezier extrema against recorded bounds, cell containment, theme
paint, text contrast >=4.5:1 and marker contrast >=3:1, annotation shape and
order, range geometry, provided content, stable date label geometry, static
SVG, font lock and A0 semantic/viewport parity. The macOS CI renders twice and
checks byte replay on the same runner, then uses librsvg to produce actual PNGs
and an A4 PDF, verifies PNG dimensions and actual PDF MediaBox through CoreGraphics' PDF parser, and uploads specimens
and receipts. The renderer version is recorded, not a fixed reproducibility
claim across librsvg releases. PNG dimension checks are not a pixel match.
Linux builds/tests and verifies bundled font hashes but cannot execute CoreText.

Promotion to accepted Gold Standard requires viewing the actual returned
specimens and reviewing glyph clarity, whitespace, strokes, marker separation,
grayscale, and print output; independent raster comparison with committed
reference images is a later gate. No production PDF renderer or broad
accessibility, locale, calendar, RTL, or 31-profile conformance claim follows.
