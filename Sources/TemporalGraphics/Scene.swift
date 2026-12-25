import Foundation
import TemporalCore

public struct Size: Equatable, Sendable {
    public let width, height: Double
    public init(width: Double,height: Double) { self.width = width; self.height = height }
}
public struct Point: Equatable, Sendable {
    public let x,y: Double
    public init(x: Double,y: Double) { self.x = x; self.y = y }
}
public struct Rect: Equatable, Sendable {
    public let x,y,width,height: Double
    public init(x: Double,y: Double,width: Double,height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }
}
public struct TextStyle: Equatable, Sendable {
    public let fontFamily: String
    public let size: Double
    public let color: String
    public init(fontFamily: String,size: Double,color: String) {
        self.fontFamily = fontFamily; self.size = size; self.color = color
    }
}
public struct TextMetrics: Equatable, Sendable {
    public let width,ascent,descent,leadingOverhang: Double
    public init(width: Double,ascent: Double,descent: Double,leadingOverhang: Double = 0) {
        self.width = width; self.ascent = ascent; self.descent = descent; self.leadingOverhang = leadingOverhang
    }
}
/// Metrics are an explicit renderer/provider dependency, never estimated
/// from the number of characters inside the layout engine.
public protocol TextMeasurer: Sendable {
    func measure(_ text: String,style: TextStyle) throws -> TextMetrics
}
public enum ComponentRole: String, Sendable {
    case surface, periodTitle = "period-title", weekdayLabel = "weekday-label"
    case cellSurface = "cell-surface", cellDivider = "cell-divider", dayNumber = "day-number"
    case highlightSingle = "highlight-single", highlightRange = "highlight-range"
    case annotationDot = "annotation-dot", annotationGlyph = "annotation-glyph", contentBody = "content-body"
    case emptyPadding = "empty-padding", facetTitle = "facet-title"
    case dateMonthLabel = "date-month-label", weekIdentity = "week-identity"
    case astroTrackHeading = "astro-track-heading", astroMonthLabel = "astro-month-label"
    case astroEventGlyph = "astro-event-glyph", astroEventLabel = "astro-event-label"
    case astroEventDate = "astro-event-date", astroSourceTime = "astro-source-time"
    case astroLegend = "astro-legend", astroTrackRule = "astro-track-rule"
    case imageZone = "image-zone", imagePlaceholder = "image-placeholder", markerStrip = "marker-strip"
    case periodLabel = "period-label", periodSector = "period-sector", monthContour = "month-contour"
    case hourLabel = "hour-label", timeRule = "time-rule", timedEntry = "timed-entry", timedEntryText = "timed-entry-text"
    case clockFace = "clock-face", clockTick = "clock-tick", clockHand = "clock-hand", clockReading = "clock-reading"
    case sheetFrame = "sheet-frame", cornerOrnament = "corner-ornament"
}
/// Raster artwork embedded in a scene (JPEG or PNG, size read from the header).
/// Only the `crop` part of the picture, in pixels from the top left, fills the
/// element's rectangle. Exporters embed the bytes; nothing is fetched.
public struct SceneImage: Equatable, Sendable {
    public enum MediaType: String, Sendable { case jpeg = "image/jpeg", png = "image/png" }
    public let data: Data
    public let mediaType: MediaType
    public let pixelWidth, pixelHeight: Int
    public let crop: Rect
    init(data: Data,mediaType: MediaType,pixelWidth: Int,pixelHeight: Int,crop: Rect) {
        self.data = data; self.mediaType = mediaType; self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight; self.crop = crop
    }
}
public enum Primitive: Sendable {
    case rect(Rect,fill: String?,stroke: String?,strokeWidth: Double,radius: Double)
    case text(String,x: Double,baseline: Double,style: TextStyle)
    case circle(x: Double,y: Double,radius: Double,fill: String)
    case polygon([Point],fill: String)
    case image(Rect,SceneImage)
}
public struct SceneElement: Sendable {
    public let role: ComponentRole
    public let anchor: CivilDate?
    public let primitive: Primitive
    public let accessibilityLabel: String?
    /// What the shape is filled with in place of its colour, and the box that a gradient spans. See ``TemporalScene/filled(_:theme:)``.
    public let fill: SceneFill?
    public let fillBox: Rect?
    // Scene commands are emitted by admitted component builders.
    init(role: ComponentRole,anchor: CivilDate? = nil,primitive: Primitive,accessibilityLabel: String? = nil,
         fill: SceneFill? = nil,fillBox: Rect? = nil) {
        self.role = role; self.anchor = anchor; self.primitive = primitive; self.accessibilityLabel = accessibilityLabel
        self.fill = fill; self.fillBox = fillBox
    }
}
/// Typed metadata; canonical fiscal identity is distinct from its displayed year.
public struct FiscalSceneIdentity: Hashable, Sendable {
    public let period: FiscalPeriod
    public let naming: FiscalYearNaming
    public init(period: FiscalPeriod,naming: FiscalYearNaming) {
        self.period = period; self.naming = naming
    }
}
public struct TemporalScene: Sendable {
    public let size: Size
    public let title: String
    public let elements: [SceneElement]
    public let fiscalIdentity: FiscalSceneIdentity?
    init(size: Size,title: String,elements: [SceneElement],fiscalIdentity: FiscalSceneIdentity? = nil) {
        self.size = size; self.title = title; self.elements = elements; self.fiscalIdentity = fiscalIdentity
    }
}
