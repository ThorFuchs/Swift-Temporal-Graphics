import DiagramKit
import Foundation
import TemporalCore
import TemporalDesign
import TemporalGraphics
import TemporalSVG
import XCTest
@testable import TemporalDiagrams

/// Fixed advances per character, a little wider than Inter.
private struct FixtureMetrics: TextMeasurer, CapHeightMeasuring {
    func measure(_ text: String, style: TextStyle) -> TextMetrics {
        TextMetrics(width: Double(text.count) * style.size * 0.52, ascent: style.size * 0.78, descent: style.size * 0.22)
    }
    func capHeightPerEm(fontFamily: String) -> Double { 0.727 }
}

/// The themes `rounded` and `rounded-midnight`: the diagram profile `diagram-rounded-v1`.
final class RoundedThemeTests: XCTestCase {
    private static let rounded: [ThemeName] = [.rounded, .roundedMidnight]

    private func examples() throws -> [URL] {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/Temporal")
        return try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }.sorted { $0.path < $1.path }
    }
    private func request(_ url: URL, theme: ThemeName) throws -> DiagramRequest {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        object["theme"] = theme.rawValue
        return DiagramRequest(language: .temporal, source: String(decoding: try JSONSerialization.data(withJSONObject: object), as: UTF8.self))
    }
    /// Contrast of two `#RRGGBB` colours after WCAG 2.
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

    func testThemesComeFromTheProfile() throws {
        let tokens = try DesignTokens.atlas(), light = try tokens.theme(.rounded), dark = try tokens.theme(.roundedMidnight)
        XCTAssertEqual(light.paper, "#FFFFFF")
        XCTAssertNotEqual(light.paper, dark.paper)
        XCTAssertEqual(try tokens.foundation(for: .rounded).radius.small, 8)
        XCTAssertEqual([light, dark].map(\.fontText), ["inter/regular", "inter/regular"])
    }

    /// Words keep 4.5 to 1 on the paper and on the cell; the marks keep the pure accents.
    func testWordsAreReadable() throws {
        let tokens = try DesignTokens.atlas()
        for name in Self.rounded {
            let theme = try tokens.theme(name)
            for (what, colour) in [("ink", theme.ink), ("muted", theme.muted), ("accent", theme.accentInk), ("warm", theme.warmInk),
                                   ("secondary", theme.secondaryInk)] {
                XCTAssertGreaterThanOrEqual(try contrast(colour, theme.paper), 4.49, "\(name) \(what) on paper")
            }
            for colour in [theme.accentInk, theme.warmInk, theme.secondaryInk] {
                XCTAssertGreaterThanOrEqual(try contrast(colour, theme.missing), 4.49, "\(name) \(colour) on a cell")
            }
            for fill in theme.season + [theme.accentSoft, theme.warmSoft, theme.secondarySoft, theme.missing] {
                XCTAssertGreaterThanOrEqual(try contrast(theme.ink, fill), 4.5, "\(name) ink on \(fill)")
            }
        }
    }

    func testTheOtherThemesKeepTheirCornersAndColours() throws {
        let tokens = try DesignTokens.atlas()
        for name in ThemeName.allCases where !name.isRounded {
            let theme = try tokens.theme(name)
            XCTAssertEqual(try tokens.foundation(for: name).radius.small, tokens.foundation.radius.small)
            XCTAssertEqual([theme.accentInk, theme.warmInk, theme.secondaryInk], [theme.accent, theme.warm, theme.secondary])
        }
    }

    /// No example draws a word in a mark colour that is too pale, or in another face than Inter.
    func testEveryExampleDrawsInBothThemes() throws {
        let tokens = try DesignTokens.atlas()
        for url in try examples() {
            for name in Self.rounded {
                let scene = try TemporalDiagramEngine.scene(for: request(url, theme: name), measurer: FixtureMetrics())
                let paper = try tokens.theme(name).paper, ink = try tokens.theme(name).ink
                for element in scene.elements {
                    guard case let .text(text, _, _, style) = element.primitive, style.fontFamily != "Temporal Astro Symbols" else { continue }
                    XCTAssertTrue(style.fontFamily.hasPrefix("inter/"), "\(url.lastPathComponent): \(text) in \(style.fontFamily)")
                    // A clock at night has numbers in the colour of the paper on a dial in the colour of the ink.
                    XCTAssertGreaterThanOrEqual(try contrast(style.color, style.color == paper ? ink : paper), 4.49, "\(url.lastPathComponent): \(text)")
                }
            }
        }
    }

    #if canImport(CoreText) && canImport(CryptoKit)
    /// The weights are instances of one variable file, so they have to measure differently.
    func testInterLoadsWithItsWeights() throws {
        let fonts = try TemporalDiagramEngine.roundedFonts.get()
        let widths = try ["inter/regular", "inter/regular@500", "inter/regular@600"].map {
            try fonts.measure("December 2026", style: TextStyle(fontFamily: $0, size: 40, color: "#000000")).width
        }
        XCTAssertLessThan(widths[0], widths[1])
        XCTAssertLessThan(widths[1], widths[2])
        XCTAssertThrowsError(try PinnedCoreTextFonts.bundled(catalogFaces: ["inter/regular@2000"]))
        XCTAssertThrowsError(try PinnedCoreTextFonts.bundled(catalogFaces: ["source-sans-3/semibold@600"]))
    }

    /// The optical size stays fixed, so a text grows in proportion to its size.
    func testInterKeepsItsShapeAtEverySize() throws {
        let fonts = try TemporalDiagramEngine.roundedFonts.get()
        for face in ["inter/regular", "inter/regular@600"] {
            func width(_ size: Double) throws -> Double {
                try fonts.measure("December 2026", style: TextStyle(fontFamily: face, size: size, color: "#000000")).width / size
            }
            XCTAssertEqual(try width(10), try width(40), accuracy: 0.001, face)
        }
    }

    func testEveryExampleRendersWithInter() throws {
        for url in try examples() {
            for name in Self.rounded {
                switch TemporalDiagramEngine.artwork(for: try request(url, theme: name)) {
                case .success(let artwork): XCTAssertGreaterThan(artwork.svg?.count ?? 0, 1_000, url.lastPathComponent)
                case .failure(let error): XCTFail("\(url.lastPathComponent) \(name): \(error)")
                }
            }
        }
    }
    #endif
}
