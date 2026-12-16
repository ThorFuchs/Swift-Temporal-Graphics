import TemporalDesign

/// Reusable seven-column kernel. Month profile decides the vertical budget;
/// content mode and theme never alter the cell geometry.
public struct PeriodGrid: Sendable {
    public let size: Size
    public let columns: Int
    public let rows: Int
    public let cells: [Rect]
    public let header: Rect
    public let weekdayBand: Rect
    public init(size: Size,rows: Int,tokens: DesignTokens.FoundationTokens,profile: MonthProfile) throws {
        guard size.width.isFinite,size.height.isFinite,size.width > 0,size.height > 0,
              size.width <= 100_000,size.height <= 100_000,(4...6).contains(rows)
        else { throw GraphicsError.invalidViewport }
        let f = tokens
        let margin = f.layout.margin
        let width = size.width - 2*margin
        let y = margin + f.layout.header
        let height = size.height - y - f.layout.footer
        let cw = width / 7, ch = height / Double(rows)
        let inset = f.layout.contentInset
        let minHeight = profile == .folio
            ? f.type.subtitle*1.5 + 2*inset + f.space.xs + f.layout.minimumContentBody
            : f.type.day*1.5 + 2*f.space.sm + 2*f.space.xs + f.space.xs
        guard cw >= 2*inset + f.type.day*2, ch >= minHeight else { throw GraphicsError.invalidViewport }
        self.size = size; self.rows = rows; self.columns = 7
        header = Rect(x:margin,y:margin,width:width,height:f.layout.header-f.space.xl)
        weekdayBand = Rect(x:margin,y:y-f.space.xl,width:width,height:f.space.xl)
        cells = (0..<(7*rows)).map {
            Rect(x:margin+Double($0%7)*cw,y:y+Double($0/7)*ch,width:cw,height:ch)
        }
    }
}
