import TemporalDesign

/// Uniform six-week slots and shared row/column geometry across modes and themes.
/// Bounded layout, with all dimensions derived from the A0 token system.
struct MonthFacetLayout {
    let title: Rect
    let facets: [Rect]
    let cellWidth: Double
    let cellHeight: Double
    let titleHeight: Double
    let weekdayHeight: Double
    let gridOffset: Double

    init(size: Size,count: Int,tokens f: DesignTokens.FoundationTokens) throws {
        guard [size.width,size.height].allSatisfy({$0.isFinite && $0 > 0 && $0 <= 100_000}),
              (2...12).contains(count) else { throw GraphicsError.invalidViewport }
        let columns = min(3,count), rows = (count+columns-1)/columns
        let margin = f.layout.margin, gap = f.space.lg
        let headerHeight = f.type.title*1.5 + f.space.lg
        let width = size.width-2*margin-Double(columns-1)*gap
        let height = size.height-margin-headerHeight-f.layout.footer-Double(rows-1)*gap
        let fw = width/Double(columns), fh = height/Double(rows)
        titleHeight = f.type.period*1.5
        weekdayHeight = f.type.weekday*1.5
        gridOffset = titleHeight+weekdayHeight+f.space.xs
        cellWidth = fw/7; cellHeight = (fh-gridOffset)/6
        // Three compact markers (diameter xs, gap xs), one xs inset per side.
        // The labels and marker positions are reserved even in structure mode.
        let minW = max(f.type.smallDay*2, Double(f.layout.annotationCapacity*2+1)*f.space.xs)
        let minH = f.type.smallDay*1.5+3*f.space.xs
        guard cellWidth >= minW,cellHeight >= minH else { throw GraphicsError.invalidViewport }
        title = Rect(x:margin,y:margin,width:size.width-2*margin,height:f.type.title*1.5)
        facets = (0..<count).map {
            Rect(x:margin+Double($0%columns)*(fw+gap), y:margin+headerHeight+Double($0/columns)*(fh+gap),
                 width:fw,height:fh)
        }
    }

    func cell(facet: Int,index: Int) -> Rect {
        let r = facets[facet]
        return Rect(x:r.x+Double(index%7)*cellWidth,y:r.y+gridOffset+Double(index/7)*cellHeight,
                    width:cellWidth,height:cellHeight)
    }
}
