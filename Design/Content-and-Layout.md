# Content and layout contract — R1

Status: audited design candidate.

## Independent axes

A profile fixes a temporal projection and a layout kernel. A content mode declares what the author supplies and which layout behavior is legal. An analytical binding declares value semantics independently. A theme controls visual styling, not chronology, data admission or identity.

Structure mode needs a finite explicit temporal context. No selected units or observations are necessary for calendar structure. Clocks displaying a reading always require an explicit time. A nominal hour grid is a calendar reference graphic rather than a clock reading.

Highlight mode takes established temporal anchors and ranges. It changes appearance only. Preserve label position and cell geometry; support selection of zero, one or multiple units. Distinguish highlighted days from range membership and source identities. Range bands must split at layout boundaries. No selection state or click behavior.

Annotation mode reserves a bounded auxiliary region. Admit static icons, symbols, dots and compact badges; short badge labels only if their size is bounded. Multiple annotations need stable order and priority. Default overflow is a diagnostic; optional explicit policies may collapse to a visible count or select declared priorities. A badge cannot silently become a full content body. If the region is reserved, changing annotation count does not reflow the grid.

Content mode defines a cell or entry header, body, inset, alignment, typography and fitting contract. Admit bounded plain/styled text, icon groups, and approved static vector/graphic payloads. The text and graphic measurements may affect row/column layout under a declared finite layout budget. Keep date/time identity independent of the body. Permit empty bodies; preserve consistent shared row heights where appropriate. No HTML execution, arbitrary view runtime, controls, callbacks or nested unbounded rendering. No arbitrary rich document layout in V1.

Timed-entry profiles admit supplied entries, not arbitrary event editing or generated allocations. Overlap lane assignment is visual only, stable, and independent of input dictionary order. An entry spanning midnight must be prepared explicitly before layout. A nominal day or week does not claim elapsed SI geometry.

Analytical binding is separately gated per profile and specimen. A color scale or numeric label must state its source, missing-value policy, aggregation and legend. Coverage of unique civil days differs from observation count. Embedded charts are static content composition, not a calendar's statistical computation.

## Geometry and quality

Compact profiles deliberately refuse cell bodies. Spacious content profiles must not be forced into the compact layout. Select a finite canvas or allowed intrinsic size, measure text with the selected font provider, then lay out and export. Preserve readable minimum font size; refuse infeasible requests or use an explicitly requested visible overflow policy. Do not silently drop, clip or shrink meaning away. TG10 month and year sheets (decision 2026-12-21) compensate by default: spacing, cell padding, weekday label form, title size/abbreviation and finally all roles proportionally, never below the medium's legibility floor. Every applied stage is reported in the layout report; `.refuse` stays available as an explicit policy, and a preset change is never taken silently.

Modes are allowed requests, not necessarily independently mixable overlays. R1 does not yet admit arbitrary stacking of content, annotations and analytical encodings. Explicit combination contracts, budgets, font metrics and supported content resources must be qualified before implementation admission.

Appearance includes typographic scale, rhythm, spacing, heading treatment, separators, weekend display, subtle emphasis, legend and whitespace. Calendar identity, time granularity, week numbering and valid units are never inferred from aesthetic styling. Light/dark, editorial, minimal, monochrome and other design treatments are themes, not separate temporal profiles.

## Static export

No interactive affordances, date pickers, drag handles, hover effects or navigation chrome. Accessibility descriptions and source-to-cell provenance can be exported as static metadata. Export targets and exact rendering tolerances remain qualification work.
