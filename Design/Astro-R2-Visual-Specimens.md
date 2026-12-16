# Astro R2 — astronomical calendar visual candidate

## Product boundary

The optional TemporalAstroGraphics product owns the domain-to-presentation
adapter; TemporalGraphics receives a typed layout-only mark/track model and
does not depend on either astronomy resource. Existing TemporalCore,
TemporalFoundation, calendar graphics and fiscal specimen contracts remain
intact. TemporalSVG's original default Noto font path is unchanged; opt-in
symbol font loading uses an independent lock.

Two initial specimen families:
- Annual six-track calendar matrix: twelve Gregorian month rows, lunar
  quarter-date pairs, Earth-orbit entries, IAU solar constellation entries,
  tropical, Fagan/Bradley and Lahiri zodiac entries. The IAU track uses
  canonical abbreviations, including Oph; no equal-angle implication.
- Monthly event agenda: choose one solar reference plus lunar and Earth
  orbit events. Nominal civil day, explicit source date/minute and source
  time-scale label. Same-day display order uses date then track, not a
  false ordering of mixed UT/GMT and nominal model UTC instants.

The visual family uses the five existing A0 themes; token-derived
space/type/stroke/palette, a dedicated AstroVisualTokens role, common
AstroSceneBuilder typography and glyph component, fit checks using actual
font metrics, component-level roles and CivilDate anchors. Localized
labels cover en-GB, en-US, de-DE and fr-FR. Local timezone projection is
explicit and uses the appropriate catalog policy; current default is
source-reported dates. No astrological interpretation, automatic cultural
classification, system-current locale/timezone or alternative calendar.

## Unicode outline admission

DejaVu Sans 2.37, available in the qualification environment, subset to
four principal geometrical moon-phase scalars and twelve Unicode zodiac
scalars; renamed TemporalAstroSymbols-Regular. Source font SHA256
57f73e11f51999432bf7ab22ce55b6f945d5eca1bf824404cfa9ec2e3718c84e.
See copied upstream notices and the reproducible fontTools subset recipe.
Subset is 19,132 bytes, pinned SHA256
1e2d277752718b3e378dd14cf3ecb56b4f0b3be26466d00f65530f2997c30c6e.
The renderer admits only one of the 16 explicit BMP base scalars through
direct CoreText glyph-to-outline mapping, no variation-selector fallback,
no emoji fonts, no synthesized icons. The R1A semantic text/emoji selector
API remains unchanged. This first visual admission does not cover the
eight pictographs or Ophiuchus glyph; canonical IAU abbreviations are
used instead. The license text accompanies the resource.

## Native evidence / review gate

14 deterministic native SVG candidates: five annual themes plus five
monthly IAU agendas, German local-time annual and tropical agenda, French
Lahiri agenda, US Fagan/Bradley agenda. All are native CoreText outlined
paths, independently replayed and compared; existing TG05 goldens
remain unchanged. Separate independent qualification verifies admitted
glyph maps, event conservation, role counts and ink bounds, then rasterizes
all SVGs using librsvg. All 14 original native renderings were reviewed
against this two-family scope. The reviewed SVG/RGBA reference and CI
regression gate are described in [Astro R2 visual qualification](Astro-R2-Visual-Qualification.md).
This is a fixed visual regression baseline, not a public release approval;
the R1C redistribution gate remains pending.
