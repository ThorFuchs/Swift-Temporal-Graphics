import DiagramKit
import Foundation
import TemporalDesign
import TemporalDiagrams
@testable import TemporalGraphics
import TemporalSVG
import XCTest
#if canImport(CoreText) && canImport(CryptoKit)
import CoreGraphics
#endif

private struct Metrics: TextMeasurer {
    func measure(_ text: String, style: TextStyle) -> TextMetrics {
        TextMetrics(width: Double(text.count) * style.size * 0.5, ascent: style.size * 0.78, descent: style.size * 0.22)
    }
}

final class SceneFillTests: XCTestCase {
    private func theme(_ name: ThemeName) throws -> DesignTokens.Theme { try DesignTokens.atlas().theme(name) }
    private func scene(_ example: String, _ theme: ThemeName) throws -> TemporalScene {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/Temporal/\(example).temporal.json")
        var document = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        document["theme"] = theme.rawValue
        let source = String(decoding: try JSONSerialization.data(withJSONObject: document), as: UTF8.self)
        return try TemporalDiagramEngine.scene(for: DiagramRequest(language: .temporal, source: source), measurer: Metrics(), finish: .refined)
    }
    private func fade(_ from: String, _ to: String) -> SceneFill { .gradient(angle: 0, stops: [.init(offset: 0, color: from), .init(offset: 1, color: to)]) }
    private func dots(_ ground: String, _ color: String) -> SceneFill {
        .tile(SceneTile(width: 8, height: 6, background: ground, shapes: [.init(.rectangle(x: 0, y: 0, width: 4, height: 3), color: color)]))
    }

    /// Every entry of the timetable has the fill of its tone, the bar beside it keeps the full colour.
    func testEntriesTakeTheFillOfTheirTone() throws {
        for name in [ThemeName.rounded, .roundedMidnight] {
            let theme = try theme(name), plain = try scene("week-timetable", name)
            let fills = [AnnotationMark.accent: dots(theme.paper, theme.accentSoft), .warm: fade(theme.paper, theme.warmSoft)]
            let filled = plain.filled(fills, theme: theme)
            var count = 0
            for (before, after) in zip(plain.elements, filled.elements) {
                let expected: SceneFill? = switch before.primitive.fill { case theme.accentSoft: fills[.accent]; case theme.warmSoft: fills[.warm]; default: nil }
                XCTAssertEqual(after.fill, expected)
                XCTAssertEqual(after.fill == nil, after.fillBox == nil)
                if expected != nil { count += 1 }
            }
            XCTAssertEqual(count, 6)
            XCTAssertEqual(SVGExporter.render(plain.filled([:], theme: theme)), SVGExporter.render(plain))
        }
    }

    /// A word on a fill in the full accent could not be read, so the tone keeps its colour.
    func testAFillThatHidesWordsIsLeftOut() throws {
        let theme = try theme(.rounded), plain = try scene("week-timetable", .rounded)
        let filled = plain.filled([.accent: dots(theme.paper, theme.accent), .warm: fade(theme.paper, theme.warmSoft)], theme: theme)
        XCTAssertTrue(filled.elements.allSatisfy { $0.fill == nil || $0.primitive.fill == theme.warmSoft })
        XCTAssertTrue(filled.elements.contains { $0.fill != nil })
        let broken: [SceneFill] = [fade("blue", theme.paper), .gradient(angle: .nan, stops: [.init(offset: 0, color: theme.paper), .init(offset: 1, color: theme.paper)]),
                                   .gradient(angle: 0, stops: []), .tile(SceneTile(width: 0, height: 4, background: theme.paper, shapes: []))]
        for fill in broken { XCTAssertTrue(plain.filled([.accent: fill], theme: theme).elements.allSatisfy { $0.fill == nil }) }
    }

    /// The square end of a band lies on its round piece. Both have one gradient.
    func testTheEndsOfABandShareItsGradient() throws {
        let theme = try theme(.rounded), filled = try scene("continuous-week-grid", .rounded).filled([.accent: fade(theme.paper, theme.accentSoft)], theme: theme)
        let boxes = filled.elements.compactMap(\.fillBox)
        XCTAssertEqual(boxes.count, 4)
        XCTAssertEqual(boxes[0], boxes[1])
        XCTAssertEqual(boxes[2], boxes[3])
        XCTAssertNotEqual(boxes[0], boxes[2])
        XCTAssertEqual(SVGExporter.render(filled).components(separatedBy: "<linearGradient ").count, 3)
    }

    func testSVGDefinesAPatternOnce() throws {
        let theme = try theme(.rounded), filled = try scene("week-timetable", .rounded).filled([.accent: dots(theme.paper, theme.accentSoft)], theme: theme)
        let svg = SVGExporter.render(filled, idPrefix: "c-")
        XCTAssertEqual(svg.components(separatedBy: "<pattern ").count, 2)
        XCTAssertEqual(svg.components(separatedBy: "url(#c-fill1)").count, 4)
        XCTAssertTrue(svg.contains("<pattern id=\"c-fill1\" patternUnits=\"userSpaceOnUse\" width=\"8\" height=\"6\">"))
    }

    #if canImport(CoreText) && canImport(CryptoKit)
    func testThePDFHasPatternsAndGradients() throws {
        func area(_ x: Double, _ fill: SceneFill) -> SceneElement {
            let box = Rect(x: x, y: 0, width: 40, height: 48)
            return SceneElement(role: .timedEntry, primitive: .rect(box, fill: "#FFFFFF", stroke: nil, strokeWidth: 0, radius: 0), fill: fill, fillBox: box)
        }
        let scene = TemporalScene(size: Size(width: 80, height: 48), title: "Fills", elements: [area(0, dots("#00FF00", "#FF0000")), area(40, fade("#FFFFFF", "#0000FF"))])
        let data = try PinnedCoreTextFonts.bundled().renderPDF(scene)
        let page = try XCTUnwrap(CGDataProvider(data: data as CFData).flatMap { CGPDFDocument($0)?.page(at: 1) })
        let context = try XCTUnwrap(CGContext(data: nil, width: 80, height: 48, bitsPerComponent: 8, bytesPerRow: 320, space: XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)),
                                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.drawPDFPage(page)
        let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        for (x, y, color) in [(2, 1, [255, 0, 0]), (6, 1, [0, 255, 0]), (2, 4, [0, 255, 0]), (34, 43, [255, 0, 0]), (41, 20, [250, 250, 255]), (78, 20, [5, 5, 255])] {
            let drawn = (0..<3).map { Int(bytes[(y * 80 + x) * 4 + $0]) }
            XCTAssertTrue(zip(drawn, color).allSatisfy { abs($0 - $1) <= 24 }, "\(drawn) at \(x), \(y)")
        }
    }
    #endif
}
