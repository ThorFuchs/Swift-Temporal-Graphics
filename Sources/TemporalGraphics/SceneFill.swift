import Foundation
import TemporalDesign

/// A gradient or a pattern in place of the soft colour of an area that stands for a category. Colours are `#RRGGBB`.
public enum SceneFill: Hashable, Sendable {
    /// A straight gradient across the box of the area. `angle` in degrees: 0 from left to right, 90 from top to bottom.
    case gradient(angle: Double, stops: [Stop])
    /// A tile repeated from the corner of the scene, so that neighbouring areas continue it.
    case tile(SceneTile)

    /// A colour of a gradient at `offset`, from 0 to 1. The offsets of a gradient rise.
    public struct Stop: Hashable, Sendable {
        public let offset: Double
        public let color: String
        public init(offset: Double, color: String) { self.offset = offset; self.color = color }
    }

    var colors: [String] {
        switch self {
        case let .gradient(_, stops): stops.map(\.color)
        case let .tile(tile): [tile.background] + tile.shapes.map(\.color)
        }
    }

    /// Whether it can be drawn; an area with another one keeps its colour.
    var isDrawable: Bool {
        guard colors.allSatisfy({ Self.luminance($0) != nil }) else { return false }
        switch self {
        case let .gradient(angle, stops):
            return angle.isFinite && stops.count >= 2 && stops.allSatisfy { (0...1).contains($0.offset) }
                && zip(stops, stops.dropFirst()).allSatisfy { $0.offset <= $1.offset }
        case let .tile(tile):
            return (1...1000).contains(tile.width) && (1...1000).contains(tile.height)
        }
    }

    /// Both ends of a gradient in `box`, from edge to edge at every angle.
    package static func ends(angle: Double, in box: Rect) -> (start: Point, end: Point) {
        let x = cos(angle * .pi / 180), y = sin(angle * .pi / 180), reach = 0.5 / max(abs(x), abs(y))
        func at(_ sign: Double) -> Point { Point(x: box.x + (0.5 + sign * x * reach) * box.width, y: box.y + (0.5 + sign * y * reach) * box.height) }
        return (at(-1), at(1))
    }

    static func luminance(_ hex: String) -> Double? {
        guard hex.utf8.count == 7, hex.first == "#", hex.dropFirst().allSatisfy(\.isHexDigit), let value = Int(hex.dropFirst(), radix: 16) else { return nil }
        func channel(_ shift: Int) -> Double {
            let c = Double(value >> shift & 255) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }
    static func contrast(_ a: String, _ b: String) -> Double {
        guard let a = luminance(a), let b = luminance(b) else { return 1 }
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}

/// The cell of a pattern: shapes on a ground, in points, y downwards.
///
/// A shape that crosses an edge has to come again at the opposite one, because each cell is clipped. No shape is
/// larger than the cell.
public struct SceneTile: Hashable, Sendable {
    /// One shape in one colour.
    public struct Shape: Hashable, Sendable {
        public enum Outline: Hashable, Sendable {
            case rectangle(x: Double, y: Double, width: Double, height: Double)
            case ellipse(centerX: Double, centerY: Double, radiusX: Double, radiusY: Double)
            /// Corners as x, y, x, y, …; inside by the even-odd rule.
            case polygon([Double])
        }
        public let outline: Outline
        public let color: String
        public init(_ outline: Outline, color: String) { self.outline = outline; self.color = color }
    }
    /// The size of the cell, from 1 to 1000 each.
    public let width, height: Double
    public let background: String
    /// Back to front.
    public let shapes: [Shape]
    public init(width: Double, height: Double, background: String, shapes: [Shape]) {
        self.width = width; self.height = height; self.background = background; self.shapes = shapes
    }
}

extension TemporalScene {
    /// The same scene with a gradient or pattern in the areas of a tone: timed entries, chips and ranges in its soft
    /// colour. Discs, dots, lines and the small cells of a year stay plain.
    ///
    /// Words stand on these areas. A tone keeps its colour in the whole scene where a word would be harder to read on
    /// its fill, that is below 4.5 to 1 and below its contrast with the soft colour. A fill whose strongest colour is
    /// the soft colour of the tone always passes.
    ///
    /// - Parameters:
    ///   - fills: The fill of each tone; a tone without one stays as it is.
    ///   - theme: The theme that the scene was drawn in.
    public func filled(_ fills: [AnnotationMark: SceneFill], theme: DesignTokens.Theme) -> TemporalScene {
        var bySoft: [String: SceneFill] = [:]
        for (tone, soft) in [(AnnotationMark.secondary, theme.secondarySoft), (.warm, theme.warmSoft), (.accent, theme.accentSoft)] {
            // Of two tones in one soft colour the accent comes last and wins.
            if let fill = fills[tone], fill.isDrawable { bySoft[soft] = fill }
        }
        guard !bySoft.isEmpty else { return self }
        func soft(_ element: SceneElement) -> String? {
            guard [.timedEntry, .cellSurface, .highlightRange, .highlightSingle].contains(element.role), let color = element.primitive.fill, bySoft[color] != nil else { return nil }
            return color
        }
        for (index, element) in elements.enumerated() {
            guard case let .text(_, x, baseline, style) = element.primitive else { continue }
            let point = Point(x: x + 1, y: baseline - 0.3 * style.size)
            // The word stands on the last area below it.
            guard let ground = elements[..<index].last(where: { $0.primitive.contains(point) }), let color = soft(ground), let fill = bySoft[color] else { continue }
            let least = min(4.5, SceneFill.contrast(style.color, color))
            if fill.colors.contains(where: { SceneFill.contrast(style.color, $0) < least - 0.01 }) { bySoft[color] = nil }
        }
        var last: (color: String, box: Rect)?
        let filled = elements.map { element -> SceneElement in
            guard let color = soft(element), let fill = bySoft[color], var box = element.primitive.box else { last = nil; return element }
            // A band is a round piece and square ends inside it. They share one gradient.
            if let whole = last, whole.color == color, whole.box.holds(box) { box = whole.box }
            last = (color, box)
            return SceneElement(role: element.role, anchor: element.anchor, primitive: element.primitive, accessibilityLabel: element.accessibilityLabel, fill: fill, fillBox: box)
        }
        return TemporalScene(size: size, title: title, elements: filled, fiscalIdentity: fiscalIdentity)
    }
}

extension Rect {
    func holds(_ other: Rect) -> Bool {
        other.x >= x - 1e-6 && other.y >= y - 1e-6 && other.x + other.width <= x + width + 1e-6 && other.y + other.height <= y + height + 1e-6
    }
}

extension Primitive {
    var fill: String? {
        switch self {
        case let .rect(_, fill, _, _, _): fill
        case let .circle(_, _, _, fill), let .polygon(_, fill): fill
        case .text, .image: nil
        }
    }
    /// The box around a filled shape.
    var box: Rect? {
        switch self {
        case let .rect(r, _, _, _, _): return r
        case let .circle(x, y, radius, _): return Rect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)
        case let .polygon(points, _):
            guard let left = points.map(\.x).min(), let right = points.map(\.x).max(), let top = points.map(\.y).min(), let bottom = points.map(\.y).max() else { return nil }
            return Rect(x: left, y: top, width: right - left, height: bottom - top)
        case .text, .image: return nil
        }
    }
    /// Whether the filled shape covers `p`.
    func contains(_ p: Point) -> Bool {
        guard fill != nil, let box, p.x >= box.x, p.y >= box.y, p.x <= box.x + box.width, p.y <= box.y + box.height else { return false }
        switch self {
        case let .circle(x, y, radius, _): return (p.x - x) * (p.x - x) + (p.y - y) * (p.y - y) <= radius * radius
        case let .polygon(points, _):
            var inside = false
            for (a, b) in zip(points, points.dropFirst() + points.prefix(1)) where (a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
            return inside
        default: return true
        }
    }
}
