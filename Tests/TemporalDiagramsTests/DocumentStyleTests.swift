import DiagramKit
import Foundation
import TemporalCore
import TemporalDesign
@testable import TemporalGraphics
import TemporalSVG
import XCTest
@testable import TemporalDiagrams

private struct FixtureMetrics: TextMeasurer, CapHeightMeasuring {
    func measure(_ text: String, style: TextStyle) -> TextMetrics {
        TextMetrics(width: Double(text.count) * style.size * 0.52, ascent: style.size * 0.78, descent: style.size * 0.22)
    }
    func capHeightPerEm(fontFamily: String) -> Double { 0.7 }
}

/// `DiagramRequest/style` in calendars: colours and a font that no theme has.
final class DocumentStyleTests: XCTestCase {
    private let style = DiagramStyle(fontFamily: "Inter", fontSize: 12, ink: DiagramColor(hex: "#5A0F6E"), background: DiagramColor(hex: "#FFFBE0"),
                                     lineColor: DiagramColor(hex: "#00A3A3"), accent: DiagramColor(hex: "#C8005A"),
                                     palette: ["#C8005A", "#00704A", "#E07B00", "#2E3FA8"].compactMap { DiagramColor(hex: $0) })

    private func examples() throws -> [(name: String, source: String)] {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/Temporal")
        return try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }.sorted { $0.path < $1.path }.map { url in
                var object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
                object["theme"] = nil
                return (url.lastPathComponent, String(decoding: try JSONSerialization.data(withJSONObject: object), as: UTF8.self))
            }
    }
    private func svg(_ source: String, _ style: DiagramStyle?, dark: Bool = false) throws -> String {
        var request = DiagramRequest(language: .temporal, source: source)
        request.style = style
        request.appearance = dark ? .dark : .light
        return SVGExporter.render(try TemporalDiagramEngine.scene(for: request, measurer: FixtureMetrics()))
    }
    private func colours(_ svg: String) -> Set<String> {
        Set(svg.matches(of: /#[0-9A-Fa-f]{6}\b/).map { $0.output.uppercased() })
    }

    /// No colour of the themes is left in any example, and paper, ink and accent are those of the style.
    func testTheColoursReachEveryExample() throws {
        let tokens = try DesignTokens.atlas()
        for (name, source) in try examples() {
            for dark in [false, true] {
                let theme = try tokens.theme(dark ? .midnight : .editorial)
                let own = Set(([theme.paper, theme.ink, theme.muted, theme.rule, theme.accent, theme.accentSoft, theme.warm, theme.warmSoft,
                                theme.secondary, theme.secondarySoft, theme.missing] + theme.season).map { $0.uppercased() })
                let found = colours(try svg(source, style, dark: dark))
                XCTAssertEqual(found.intersection(own), [], "\(name) dark: \(dark)")
                XCTAssertTrue(found.isSuperset(of: ["#FFFBE0", "#5A0F6E"]), "\(name): \(found.sorted())")
            }
        }
    }

    func testAThemeInTheDocumentAndAnEmptyStyleChangeNothing() throws {
        let plain = #"{"profile": "calendar.month-grid", "period": "2026-12"}"#
        XCTAssertEqual(try svg(plain, DiagramStyle()), try svg(plain, nil))
        for theme in ThemeName.allCases {
            let source = #"{"profile": "calendar.month-grid", "period": "2026-12", "theme": "\#(theme.rawValue)"}"#
            XCTAssertEqual(try svg(source, style), try svg(source, nil), theme.rawValue)
        }
    }

    /// A tone takes the fill at the place of its palette colour. Its strongest shade is the soft colour, so words stay readable.
    func testFillsReachTheTonesOfTheirColours() throws {
        let source = try XCTUnwrap(examples().first { $0.name == "week-timetable.temporal.json" }).source
        func request(_ fills: [DiagramFill], _ source: String) -> DiagramRequest {
            var request = DiagramRequest(language: .temporal, source: source)
            request.style = style
            request.style?.fills = fills
            return request
        }
        func scene(_ fills: [DiagramFill], _ source: String) throws -> TemporalScene {
            try TemporalDiagramEngine.scene(for: request(fills, source), measurer: FixtureMetrics(), finish: .refined)
        }
        let colors = try DesignTokens.atlas().styled(.editorial, with: ThemeStyle(style, fonts: nil)).theme(.editorial)
        let fills: [DiagramFill] = [.pattern(DiagramPattern("stripes.diagonal")), .plain, .gradient(DiagramGradient(angle: 0, colors: [style.palette[2], style.palette[1]]))]
        let filled = try scene(fills, source).elements.filter { $0.fill != nil }
        XCTAssertFalse(filled.isEmpty)
        for element in filled {
            switch element.fill {
            case .tile: XCTAssertEqual(element.primitive.fill, colors.accentSoft)
            case .gradient: XCTAssertEqual(element.primitive.fill, colors.warmSoft)
            case nil: XCTFail()
            }
        }
        XCTAssertEqual(Set(filled.compactMap { $0.primitive.fill }), [colors.accentSoft, colors.warmSoft])
        XCTAssertEqual(SVGExporter.render(try scene([.plain, .pattern(DiagramPattern("no.such"))], source)), SVGExporter.render(try scene([], source)))
        // A theme in the document wins over the fills too.
        let themed = source.replacing("{", with: #"{"theme": "editorial", "#, maxReplacements: 1)
        XCTAssertTrue(try scene(fills, themed).elements.allSatisfy { $0.fill == nil })
    }

    /// Words can be read in styles that name only some of the colours.
    func testMixedColoursCanBeRead() throws {
        let tokens = try DesignTokens.atlas()
        for paper in ["#FFFFFF", "#FFFBE0", "#101014", nil] {
            for name in [ThemeName.editorial, .midnight] {
                let theme = try tokens.styled(name, with: ThemeStyle(paper: paper, accents: ["#FFCC00", "#00C3D0"])).theme(name)
                for word in [theme.ink, theme.muted, theme.accentInk, theme.warmInk, theme.secondaryInk] {
                    XCTAssertGreaterThanOrEqual(try contrast(word, theme.paper), 4.45, "\(paper ?? "own") \(name) \(word)")
                }
                XCTAssertEqual(theme.accent, "#FFCC00")
            }
        }
        XCTAssertThrowsError(try tokens.styled(.editorial, with: ThemeStyle(paper: "white")))
    }

    func testAnUnknownFontKeepsTheFacesOfTheTheme() throws {
        XCTAssertNil(TemporalDiagramEngine.styleFonts(for: DiagramStyle(fontFamily: "No Such Family")))
        XCTAssertEqual(TemporalDiagramEngine.styleFonts(for: style), ThemeFonts(text: "inter/regular", medium: "inter/regular@500", display: "inter/regular@600"))
        let source = #"{"profile": "calendar.sheet-month", "period": "2026-12"}"#
        XCTAssertTrue(try svg(source, DiagramStyle(fontFamily: "No Such Family")).contains("source-sans-3"))
        XCTAssertTrue(try svg(source, style).contains("inter/regular@600"))
        XCTAssertFalse(try svg(source, style).contains("source-sans-3"))
    }

    private func contrast(_ a: String, _ b: String) throws -> Double {
        func luminance(_ hex: String) throws -> Double {
            let value = try XCTUnwrap(Int(hex.dropFirst(), radix: 16))
            func linear(_ shift: Int) -> Double {
                let part = Double((value >> shift) & 255) / 255
                return part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
        }
        let (x, y) = (try luminance(a), try luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    #if canImport(CoreText) && canImport(CryptoKit)
    func testEveryExampleRendersInTheStyle() throws {
        for (name, source) in try examples() {
            var request = DiagramRequest(language: .temporal, source: source)
            request.style = style
            switch TemporalDiagramEngine.artwork(for: request) {
            case .success(let artwork): XCTAssertTrue(artwork.svg?.contains("#FFFBE0") ?? false, name)
            case .failure(let error): XCTFail("\(name): \(error)")
            }
        }
    }
    #endif
}
