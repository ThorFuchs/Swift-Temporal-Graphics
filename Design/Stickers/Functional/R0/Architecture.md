# Functional planner resources and washi tape — exploration R0

Status: design proposal and visual studies. User-authored content, geometry,
catalogue types, and resource admission require implementation and review.

## Resource roles

| Resource | Purpose | Author-selected data | Study |
| --- | --- | --- | --- |
| Label | A background or frame for a title, date, note or short annotation | Text, locale, design, size, placement | `studies/blank-labels.png` |
| Marker | A small highlight, dot, flag or checkbox for an item | Shape, style, optional state, placement | Represented in the tracker study |
| Tracker | An arrangement of repeated markers for an explicitly provided series | Marker count and states, labels when supplied, style and placement | `studies/tracker-studies.png` |
| Washi tape | A decorative translucent-looking strip or accent | Design, length, thickness, rotation, opacity and placement | `studies/washi-tapes.png` |

The studies are generated atlases. Their labels and tracker cells illustrate
ideas; they have not been separated, checked for alpha cleanliness, or admitted
to the runtime resource catalogue. The label and tracker sheets have a visible
background haze. The washi sheet has residue in the transparent gutters and
has not been verified for seamless repetition.

## Identity and reuse

The existing motif `stationery.washi` remains available for an illustration of
washi tape. A proposed tape design identifies an actual decorative material
that can be placed in a layout. Its design identity, collection, revision and
asset references belong to a separate resource catalogue, with an explicit
link to `stationery.washi` when useful. Proposed names in this document are
design candidates; they do not reserve stable public API or imply admitted
assets.

A curated pack can refer to existing motifs and future label or tape designs.
It can be organized for a workflow, theme or season independently of the
canonical identity and primary membership of each motif. Multiple appearances
refer to the same existing motif identity. New motif IDs are proposed only for
distinct intended subjects and should be reconciled before catalogue admission.

## Labels and trackers

Keep the editable text and marker values as structured, author-supplied data.
The visual template supplies decoration, a content region and fitting rules.
The renderer lays out text using the document's typography and locale. A label
design can expose safe insets, minimum size, placement and text overflow policy.
It may supply an optional icon slot and background treatment. The application
can expose localized accessibility text and choose whether purely decorative
parts are omitted from the accessibility tree.

Trackers have explicit length and ordered state values. A seven-cell sample is
one possible template, while other counts depend on the author and layout.
Design metadata can declare the supported marker counts and spacing. Displayed
states are supplied by the caller; a picture of a tracker does not create
tracking data. A static illustration remains useful as a decorative sticker.

Candidate families include rounded and outlined labels, tabs, ticket labels,
ribbon labels, blank note boxes, single markers, weekly rows, checklist blocks,
habit grids and progress rows. These are families for review rather than
claims about nine validated template designs in the generated image.

## Washi tape designs

Proposed design record fields are `designID`, `collectionID`, `revision`,
`assetRefs`, `intrinsicSize`, `opacity`, `endTreatment`, `lengthMode` and
optional `repeatPeriod`. Resources can contain a complete fixed-length strip,
or a center tile with separately authored left and right ends. A renderer may
resolve them from local resources and render within the caller's layout.

- **Fixed strip** preserves a complete original illustration and its ends. The
  caller controls the final placement and scale.
- **Repeatable strip** uses a tested seamless center and distinct end caps.
  The layout chooses a length and places repeat tiles without stretching the
  motif. The implementation must define behavior for lengths shorter than
  both end caps and for any partial final repeat.
- **Stretchable treatment** is an explicit design option for patterns where
  stretch remains acceptable. It is selected by the design and renderer.

Record source and generated asset hashes, color space and alpha, tile period,
end geometry, and any reproducibility parameters. Inspect seams at multiple
lengths and export scales. Preview on light, dark and printed backgrounds and
check opacity over actual calendar content. Keep rotated bounds and clipping
explicit. SVG and PDF exports may embed the approved PNG artwork when the
document renderer supports it. A tape strip is decorative unless the author
assigns meaningful accessible content.

The first concepts explore botanical sprigs, waves, dots, blossoms, pinstripes,
gingham, geometry, stars and leaves. Each requires independent review for
texture, edges, translucency and repeatability before production.

## Relationship to calendar layouts

Temporal Graphics chooses an available region and its placement rules. The
author supplies the decoration, the associated entry and content. For crowded
cells, the renderer must handle fit and overflow according to the active
layout contract. Decoration should not silently obscure date labels or
quantitative marks. Explicit overlay is a separate presentation choice.

## Production and review

1. Review the visual studies and confirm the intended design families.
2. Produce original source resources at usable resolution with clean alpha.
3. Qualify label insets, text fitting and contrast, and test actual localized
   examples at relevant sizes.
4. For repeatable tapes, verify end caps, tile seams, alpha and export behavior.
5. Connect accepted designs to versioned manifests and optional providers.
6. Integrate with calendar and document renderers and test placement,
   accessibility and offline export.

## Research references

- https://www.erincondren.com/toile-sticker-book
- https://thehappyplanner.com/collections/sticker-packs/products/value-pack-stickers-hooray-seasons
- https://passionplanner.com/products/everyday-functional-trackers-sticker-book
- https://www.midori-japan.co.jp/english/products/journal-sticker/
- https://www.archerandolive.com/en-gb/products/gentle-breeze-printable-sticker
