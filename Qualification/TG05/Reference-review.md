# TG05-R3 reviewed F0 reference

Reference commit: `e1ebaf60b813b95b2ad679a754c7f3fb208fc1eb` (R2).
CI: [49760090964](https://github.com/ThorFuchs/Swift-Temporal-Graphics/actions/runs/49760090964).
Artifact: 16979723275, SHA-256 `1e79fbdc19ea51d478187e469c8b2f0f54e93b8eadc89e2acc1378c3e86c5556`.

The complete returned archive was retrieved and checked against its CI digest.
All 40 native PNGs were reviewed in grouped contact sheets: grid/folio, all
admitted modes, five themes and five edge cases. Two Editorial representatives
were separately inspected at native size. The 20 highlight/annotation specimens
were additionally inspected in grayscale; range outlines and marker shapes
remain distinguishable at the specimen scale. A PDF page was actually rasterized
and inspected at 96 dpi; this is a screen proof, not a physical print proof.
No visible clipping, gross overlap, missing dates or broken layout was found.
Hairline panel outlines and the small folio notes are intentionally quiet:
their legibility at smaller publication sizes is not admitted here.

Reference/ retains the exact 40 PNGs and one PDF; their Git blobs were
independently checked against local bytes. reviewed-reference.json stores the
SHA-256 of every outlined SVG and the SHA-256 of big-endian width/height
followed by canonical RGBA8 rows. The stdlib PNG decoder was independently
cross-checked against Pillow for every image. Replays compare actual decoded
pixels, not merely image dimensions or compressed bytes. The entire recorded
librsvg version/library signature must match, otherwise requalification is
required; no cross-renderer or cross-version equivalence is asserted.

This is an engineering visual regression reference for the narrow F0 envelope
and the exact reviewed specimens, not a general design-system certification,
full-size inspection of every file, physical print approval, accessibility or
multilingual admission. The reference does not supersede the A0 design targets.
