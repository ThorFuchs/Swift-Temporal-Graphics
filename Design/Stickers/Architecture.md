# GD-R4 — Sticker Resource System, R1

Status: curated semantic inventory and production contract, not shipped PNGs,
not a new visualization engine. Based on GD-R2 main 4e52b951b8b17992ec659fe91050c7c2ed3ca207.
GD-R3 Paint work remains independent; no package manifest, existing design
resources, engine code, or runtime dependency changes in this wave.

## Three semantic levels, one orthogonal visual axis

Domain (navigation) → Pack (primary purpose) → Motif (stable semantic identity).
Collection is the independent visual axis: Business Studio, Editorial,
Illustrated, Playful 3D. A pack is a semantic grouping, not a style pack.
360 motifs = 6 domains × 5 packs × 12 motifs. The five packs of Business &
Leadership (60 motifs), plus Research & Discovery and Engineering & Technology
(24), default to Business Studio. Other motifs can gain Business Studio
variants if appropriate. No forced Cartesian product: 360 initial default
artwork requests; optional curated variants. The four collections could
eventually cover up to 1440 base combinations, but this is not a committed
production count.

Every motif has exactly one canonical primary pack, a stable namespaced ID,
label, visual brief, default collection and a non-identity search vocabulary.
The prefix is part of the stable ID; subsequent regrouping does not rename IDs.
Same subject in another visual style is another asset, not another motif.
Search terms are not aliases and may return multiple results. Related
purposes can overlap in real life; the identity and primary membership are
unique, not a claim that human concepts are mutually exclusive. For example
meetings.presentation means a presentation event; customers.demonstration
means customer-facing product demonstration; delivery.milestone means a
project state. A user can assign any appropriate motif without automatic
inference. A future alias table must resolve exact old IDs without collisions,
cycles, or automatic redirects based on free-text search.

### Business & Leadership

- **Meetings & Collaboration** (`meetings`) — Scheduled professional gathering or meeting format; not a deliverable or relationship stage. Default: `business-studio`.
- **Strategy & Leadership** (`strategy`) — Direction-setting and executive decisions; excludes personal task management and accounting. Default: `business-studio`.
- **Projects & Delivery** (`delivery`) — Project lifecycle, delivery gates and operational project states; not individual tasks. Default: `business-studio`.
- **Finance & Administration** (`finance`) — Business financial processes and formal administrative transactions. Default: `business-studio`.
- **Customers & Partnerships** (`customers`) — External commercial or customer lifecycle; not generic internal meetings. Default: `business-studio`.

### Knowledge & Craft

- **Personal Productivity** (`productivity`) — Personal planning and task habits; not project governance. Default: `editorial`.
- **Learning & Education** (`learning`) — Deliberate study, instruction and academic milestones. Default: `editorial`.
- **Research & Discovery** (`research`) — Evidence generation and scientific work, not general strategy. Default: `business-studio`.
- **Engineering & Technology** (`engineering`) — Technical implementation, systems work and incident operations. Default: `business-studio`.
- **Creative Studio** (`creative`) — Creative production processes; leisure activity is classified separately. Default: `editorial`.

### Everyday Life

- **Home & Household** (`home`) — Household care, upkeep and routines at home. Default: `editorial`.
- **Errands & Personal Admin** (`errands`) — Out-of-home errands or personal administrative appointments. Default: `editorial`.
- **Food & Drinks** (`food`) — Meal and refreshment occasions, not seasonal ingredients or cooking processes. Default: `editorial`.
- **Family & Social Life** (`people`) — Personal relationship occasions and social commitments, excluding formal celebrations. Default: `editorial`.
- **Health & Personal Care** (`care`) — Healthcare and personal care appointments; not status inference or medical advice. Default: `editorial`.

### Activities & Mobility

- **Travel & Transport** (`travel`) — Journeys, transport bookings and logistics; not activities at destinations. Default: `illustrated`.
- **Outdoor Adventures** (`outdoors`) — Specific outdoor recreation activities and experiences. Default: `illustrated`.
- **Sports & Fitness** (`fitness`) — Exercise or sport sessions, not general wellness. Default: `illustrated`.
- **Culture & Leisure** (`leisure`) — Recreational sessions, not creative production work. Default: `illustrated`.
- **Rest & Mindfulness** (`rest`) — Restful experiences and deliberate recovery practices. Default: `illustrated`.

### Seasons & Festivities

- **Spring** (`spring`) — Seasonal natural motifs associated with spring, not recurring events or activities. Default: `illustrated`.
- **Summer** (`summer`) — Seasonal summer imagery, not beach/travel appointments. Default: `illustrated`.
- **Autumn** (`autumn`) — Autumnal natural imagery and seasonal objects. Default: `illustrated`.
- **Winter** (`winter`) — Winter weather and seasonal comfort objects, separate from religious festivities. Default: `illustrated`.
- **Festive Traditions** (`festivities`) — Explicit author-selected cultural or religious observance, not inferred dates or identities. Default: `illustrated`.

### Celebration & Expression

- **Personal Celebrations** (`celebrations`) — Life events and celebratory occasions, not mere decoration or generic emotion. Default: `playful-3d`.
- **Mood & Feelings** (`emotions`) — Illustrative self-selected emotional states, not diagnoses or inferred moods. Default: `playful-3d`.
- **Little Joys** (`little-joys`) — Non-event symbolic embellishments; no asserted emotional state. Default: `playful-3d`.
- **Animal Friends** (`animals`) — Recognizable original animal artworks, not branded characters or literal pet commitments. Default: `playful-3d`.
- **Decorative Papeterie** (`stationery`) — Decorative layout accents, not event glyphs or interactive controls. Default: `editorial`.

## Access and resource authority

- `StickerMotifID`, `StickerCollectionID`, positive asset revision and stable
  asset identity `motif@collection@revision`. Catalog revisions are separate
  from asset revisions. Collection default only when omitted by author.
- `StickerSelector` is an author request. Resolve through a frozen catalog
  snapshot to exact asset identity and verified PNG bytes. A plan-only motif
  returns unavailable, never a placeholder or OS emoji. Unknown motif,
  collection, revision, or malformed identity is an explicit diagnostic.
  Missing variant is not silently replaced by the default variant.
- Future `StickerCatalog` supports listing domains/packs, exact motif lookup,
  listing available variants, search by labels/tags/localized strings, and
  explicit resolution. Display labels and translations are not IDs.
- `GraphicsDesign` owns portable identifiers and provider contracts;
  optional `GraphicsDesignStickers` owns curated binary resources, not the
  full core and not a dependency of every engine. Consumers can supply their
  own scoped provider/pack with versioned identity. No runtime network.
  WASI caller-provided bytes or selected resources only; no all-assets
  embedding into the portable core. Actual Swift API and binary target are
  a later qualification step, not added by R1.
- DTCG stays the token authority for color/dimension/typography. A sticker
  is external artwork, not a new DTCG paint or font type. Generic frame
  and attachment sizes may reference design dimensions; choose a separate
  sticker-size role (candidate 16, 24, 32, 48, 64, 96 px), not marker radius
  or font size. Theme does not recolor the actual image.

## Temporal and other consumers

The existing Temporal Graphics annotation mode reserves a bounded auxiliary
region; its content mode admits approved static graphic payloads. Stickers
are static annotations or bounded cell content with author-supplied civil
date or entry identity. No event/holiday/time-zone inference. Calendar
projection owns anchor, fitting, collision, visible overflow and protecting
date labels. A compact profile can reject sticker content. An annotation
does not reflow the grid unless the selected content contract permits it.
No silent clipping, shrinking below readable size, or overlay of quantitative
marks. Preserve data geometry. Optional scrapbook placement can be bounded,
deterministically seeded and explicitly selected, not random on each render.
Other engines may use sticker attachments only on admitted annotations,
captions, or decorative slots. No arbitrary emoji/icon/flag system.
SVG: locally supplied, validated PNG bytes as embedded data image; PDF:
only sticker image is raster, remaining elements stay vector where supported.
No external URL, HTML, scripts or generic image parser surface added here.

## Production strategy

The [production plan](production-plan.json) enumerates 360 base requests
plus the 54-request review pilot. Five 3×3 groups (45 primary concept assets):
Executive meetings, Project delivery, Editorial everyday, Illustrated
celebrations, Little joys. P06 compares three shared motifs (presentation,
coffee, birthday) across all four collections, nine additional variants.
Pilot and base requests overlap intentionally: resolve by exact asset key,
reuse matching admitted images, never double-produce. Illustrated birthday
and other pilot variants can differ from the default, so full default
coverage may still require an additional variant. Business Studio has 84
default requests, not only the 18 pilot motifs.

Generation is offline at asset creation. Original art, no platform sticker
exports, brand logos, third-party mascots, lettering, private photos or
unlicensed source illustrations. No model-specific availability promise.
3×3 sheets are review planning grids; master images must be individually
identified, transparent, cropped and inspected before acceptance. Prefer
individual 1024 px masters and 512 px RGBA PNG package derivatives; 128 px
optional small preview. Preserve transparent margin and consistent perceived
size, clean silhouette, sRGB, no matte fringe, no clipped borders. Avoid
too-thin details or ambiguous similar silhouettes. Business style: adult
editorial objects, not UI icons or cartoon faces. Cultural festival motifs
require specific visual accuracy review; dates and identity are never
inferred. No medical or emotional claims from artwork.

Proposed admission manifest fields: assetID, motifID, collectionID, revision,
status, byteCount, SHA256, width, height, colorSpace, alphaBounds, opticalBounds,
accessibilityLabel/locale, generationProvenance (tool/model if known, date,
prompt/brief revision, source/output hashes), rights/notice review, reviewer
decision and small-size evidence. Master and derived file identities differ.
No font bytes distributed. No arbitrary user-uploaded images accepted through
the bundled catalog loader until a separate untrusted-image policy is qualified.
Strict resource quotas (decoded dimensions, compressed bytes, total budget),
PNG decoder verification, no animated PNG, transparent edge/alpha checks,
small-size tests at 24/32/48/64/128/512px, light/dark/print contrast and calendar
cell tests. Accessibility text describes the intended annotation, not only
its visual form; purely decorative artwork may be marked decorative explicitly.
No admission merely because a PNG was generated or passes file checks.

Storage: 360 base images at an assumed 50–150 KiB each = 17.58–52.73 MiB;
54 pilot images at the same assumption = 2.64–7.91 MiB. Estimates only; measure
actual optimized PNGs, avoid lossy alpha/color changes, select pack-level
distribution and optional high-resolution extras. Do not bundle master artwork
in the runtime target by default.

## Gates

- GD-R4A: inventory and exact primary membership, earlier 12-pack crosswalk.
- GD-R4B: schemas, selector resolution rules, production plan, executable
  structural validation. Plan-only, zero artwork/admissions.
- GD-R4C: pilot art generation and review, 54 planned requests, no fabricated
  source assets or hashes. Compare visual directions and small-size clarity.
- GD-R4D: individual PNG normalization, source/rights/quality receipts, first
  admitted assets and optional resource package.
- GD-R4E: typed catalog/provider resolution and offline native + WASI paths.
- GD-R4F: Temporal Graphics annotation/content vertical slices, vector export
  with embedded PNGs, layout/overflow/accessibility regression.
- GD-R4G: expand 360 default variants, plus selected cross-style variants;
  release only admitted assets with independently inspectable manifest.

No GD-R3 gate is closed or changed by this proposal. No package is published.
