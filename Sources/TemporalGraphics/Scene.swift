import TemporalCore

public struct Size: Equatable, Sendable {
    public let width, height: Double
    public init(width: Double,height: Double) { self.width = width; self.height = height }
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
    public let width,ascent,descent: Double
    public init(width: Double,ascent: Double,descent: Double) {
        self.width = width; self.ascent = ascent; self.descent = descent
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
    case annotationDot = "annotation-dot", contentBody = "content-body"
    case emptyPadding = "empty-padding"
}
public enum Primitive: Sendable {
    case rect(Rect,fill: String?,stroke: String?,strokeWidth: Double,radius: Double)
    case text(String,x: Double,baseline: Double,style: TextStyle)
    case circle(x: Double,y: Double,radius: Double,fill: String)
}
public struct SceneElement: Sendable {
    public let role: ComponentRole
    public let anchor: CivilDate?
    public let primitive: Primitive
    // Scene commands are emitted by admitted component builders.
    init(role: ComponentRole,anchor: CivilDate? = nil,primitive: Primitive) {
        self.role = role; self.anchor = anchor; self.primitive = primitive
    }
}
public struct TemporalScene: Sendable {
    public let size: Size
    public let title: String
    public let elements: [SceneElement]
    init(size: Size,title: String,elements: [SceneElement]) {
        self.size = size; self.title = title; self.elements = elements
    }
}
