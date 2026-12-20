# Executive Meetings

Swift Graphics Design · Business Studio · GD-R4C P01 · Artwork review, revision 1

The asset candidates follow the nine selectors in the GD-R4 sticker production plan at commit `2673514612842468de5bb1edf571052cf6980099`. The assets and their order are recorded in `manifest.json`.

| Path | Contents |
| --- | --- |
| `assets/business-studio/meetings/` | Nine non-animated 512 × 512 sRGB RGBA PNG candidates with clear transparent margins |
| `review/Executive-Meetings-R1.png` | Labeled 3 × 3 contact sheet |
| `review/Executive-Meetings-size-proof.png` | Each candidate at 24, 32, 48, 64 and 128 pixels on light and dark calendar colors |
| `source/Executive-Meetings-source-sheet.png` | Original revised ImageGen atlas with alpha |
| `source/generation-brief.md` | Generation brief and revision prompt |
| `manifest.json` | Exact selectors, provenance, pixel bounds, byte counts and SHA-256 digests |

The exported PNGs are derived from the 1254 × 1254 atlas. Their source artwork bounds are measured in the manifest. Each cutout is centered using its alpha bounds and resampled onto a clear 512-pixel canvas. Detached alpha speckles are excluded while the main silhouettes and nearby antialiasing are retained. The stand-up sticker preserves both the standing group and the task board.

Board meeting and team sync both depict tables. The oval footprint, chairs and six documents distinguish board meeting from the circular table and three notebooks in team sync. The workshop, stand-up and retrospective share a board motif. The figure group and return arrow carry their semantic differences at calendar size. The chairs in one-to-one and the conference lanyard lose contrast on the dark surface at 24 pixels. The workshop and retrospective boards also look more similar at that size. The size proof documents that trade-off for visual review.

The review decision and rights/notice review are pending. The 512-pixel derivatives come from artwork regions smaller than 512 pixels. Individual native 1024-pixel masters, print proof, runtime resource admission and Swift integration are separate steps. The underlying catalog and production plan come from draft PR #2. The archive is a portable review candidate.
