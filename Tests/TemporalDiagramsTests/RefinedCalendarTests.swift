import DiagramKit
import Foundation
import TemporalCore
import TemporalDiagrams
import TemporalGraphics
import XCTest

private struct Metrics: TextMeasurer {
    func measure(_ text: String, style: TextStyle) -> TextMetrics {
        TextMetrics(width: Double(text.count) * style.size * 0.52, ascent: style.size * 0.78, descent: style.size * 0.22)
    }
}

final class RefinedCalendarTests: XCTestCase {
    private func scene(_ source: String, _ finish: CalendarFinish = .refined) throws -> TemporalScene {
        try TemporalDiagramEngine.scene(for: DiagramRequest(language: .temporal, source: source), measurer: Metrics(), finish: finish)
    }
    private func examples() throws -> [(name: String, document: [String: Any])] {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/Temporal")
        return try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasSuffix(".temporal.json") && !$0.lastPathComponent.hasPrefix("sheet-") }
            .sorted { $0.path < $1.path }
            .map { ($0.lastPathComponent, try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: $0)) as? [String: Any])) }
    }
    private func texts(_ scene: TemporalScene) -> [(text: String, box: Rect)] {
        scene.elements.compactMap { element in
            guard case let .text(text, x, baseline, style) = element.primitive else { return nil }
            let width = Double(text.count) * style.size * 0.52
            return (text, Rect(x: x, y: baseline - style.size * 0.7, width: width, height: style.size * 0.7))
        }
    }

    /// Every example fits its page: no word leaves it and no two words share a place, on an open page and on the usual one.
    func testWordsStayApartOnEveryPage() throws {
        let all = try examples()
        XCTAssertGreaterThan(all.count, 28)
        for (name, original) in all {
            for theme in ["rounded", "rounded-midnight"] {
                var document = original
                document["theme"] = theme
                document["size"] = nil
                func source(_ value: [String: Any]) throws -> String { String(decoding: try JSONSerialization.data(withJSONObject: value), as: UTF8.self) }
                let usual = try scene(source(document), .plain).size
                var sized = document
                sized["size"] = ["width": usual.width, "height": usual.height]
                for (page, value) in [("open", document), ("usual", sized)] {
                    let result: TemporalScene
                    do { result = try scene(source(value)) } catch { XCTFail("\(name) \(page): \(error)"); continue }
                    if page == "usual" { XCTAssertEqual(result.size.height, usual.height, name) }
                    let words = texts(result)
                    for (i, a) in words.enumerated() {
                        XCTAssertTrue(a.box.x >= -0.5 && a.box.y >= 0 && a.box.x + a.box.width <= result.size.width + 0.5 && a.box.y + a.box.height <= result.size.height,
                                      "\(name) \(page): \(a.text) leaves the page")
                        for b in words[(i + 1)...] where a.box.x + 0.5 < b.box.x + b.box.width && b.box.x + 0.5 < a.box.x + a.box.width
                            && a.box.y + 0.5 < b.box.y + b.box.height && b.box.y + 0.5 < a.box.y + a.box.height {
                            XCTFail("\(name) \(page): \(a.text) covers \(b.text)")
                        }
                    }
                }
            }
        }
    }

    /// A long source note stands below the title and wraps; a short one stays beside it.
    func testALongNoteLeavesTheTitleItsRoom() throws {
        let long = "Moon phases and seasons courtesy of Fred Espenak, www.Astropixels.com"
        for (profile, period, title) in [("astronomy.month-event-agenda", #""2026-12""#, "December 2026"),
                                         ("astronomy.annual-track-matrix", #""2026""#, "2026")] {
            for theme in ["", #""theme": "rounded","#] {
                func page(_ note: String, width: Int) throws -> [(text: String, box: Rect)] {
                    try texts(scene("""
                    {"profile": "\(profile)", "period": \(period), "locale": "en_US", \(theme) "size": {"width": \(width), "height": 900}, "tracks": [{"id": "moon", "label": "Moon"}, {"id": "seasons", "label": "Seasons"}], "note": "\(note)",
                     "events": [{"day": "2026-12-21", "track": "seasons", "label": "Winter solstice", "time": "20:50 UTC"}]}
                    """))
                }
                func box(_ text: String, in words: [(text: String, box: Rect)]) throws -> Rect { try XCTUnwrap(words.first { $0.text == text }?.box, text) }
                let short = try page("UTC", width: 640)
                XCTAssertEqual(try box("UTC", in: short).y, try box(title, in: short).y, accuracy: 12)
                let narrow = try page(long, width: 480), heading = try box(title, in: narrow)
                let lines = narrow.filter { long.contains($0.text) && $0.text.count > 6 }
                XCTAssertEqual(lines.map(\.text).joined(separator: " "), long)
                XCTAssertGreaterThan(lines.count, 1)
                for line in lines {
                    XCTAssertGreaterThan(line.box.y, heading.y + heading.height)
                    XCTAssertLessThanOrEqual(line.box.x + line.box.width, 480)
                }
            }
        }
    }

    func testLongWordsAreDividedAtTheirJoints() throws {
        let source = #"{"profile": "calendar.week-grid", "period": {"weekContaining": "2026-12-16"}, "content": {"2026-12-17": ["Ausstellungseröffnung"], "2026-12-15": ["Redaktionsschluss"]}}"#
        let words = Set(try texts(scene(source)).map(\.text))
        XCTAssertTrue(words.isSuperset(of: ["Ausstellungs-", "eröffnung", "Redaktions-", "schluss"]), "\(words)")
    }

    /// A short entry keeps its title. What the drawing leaves out is still there for a screen reader.
    func testShortEntriesKeepTheirWords() throws {
        let source = #"""
        {"profile": "calendar.day-agenda", "period": "2026-12-16", "hours": ["09:00", "18:00"],
         "entries": [{"start": "09:00", "end": "09:15", "title": "Kurzbesprechung", "note": "Raum 2"}]}
        """#
        let result = try scene(source)
        XCTAssertTrue(texts(result).map(\.text).contains("Kurzbesprechung"))
        XCTAssertTrue(result.elements.contains { $0.accessibilityLabel?.contains("Raum 2") == true })
    }

    /// Two ranges side by side must not look like one.
    func testRangesThatTouchDifferInColour() throws {
        let source = #"{"profile": "calendar.month-grid", "period": "2026-12", "highlight": {"days": [], "ranges": [["2026-12-07", "2026-12-08"], ["2026-12-09", "2026-12-10"]]}}"#
        let fills = Set(try scene(source).elements.filter { $0.role == .highlightRange }.map { "\($0.primitive)".components(separatedBy: "fill: ").last?.prefix(12) })
        XCTAssertEqual(fills.count, 2)
    }
}
