/// Astro component-role tokens derived from the unchanged, shared A0 scale.
/// Dedicated font role is opt-in. No system emoji, no new theme palettes.
public struct AstroVisualTokens: Sendable {
    public static let symbolFontFamily = "Temporal Astro Symbols"
    public let margin, gap, rowHeight, agendaRowHeight, glyphSize, headerHeight: Double
    public let annualWidth, annualHeight, agendaWidth: Double
    public init(atlas: DesignTokens) {
        let f=atlas.foundation
        margin=f.layout.margin
        gap=f.space.sm
        rowHeight=f.space.xxl+f.space.sm
        agendaRowHeight=f.space.xxl+f.space.md
        glyphSize=f.type.period
        headerHeight=f.layout.header+f.space.lg
        annualWidth=2*margin+1264
        annualHeight=headerHeight+12*rowHeight+margin+f.space.xl
        agendaWidth=2*margin+640
    }
}
