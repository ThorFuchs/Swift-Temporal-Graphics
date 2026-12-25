import DiagramKit
import TemporalCore
import TemporalDiagrams
import TemporalGraphics
import XCTest

private struct Metrics: TextMeasurer {
    func measure(_ text: String, style: TextStyle) -> TextMetrics {
        TextMetrics(width: Double(text.count) * style.size * 0.52, ascent: style.size * 0.78, descent: style.size * 0.22)
    }
}

final class MonthFinishTests: XCTestCase {
    private func scene(_ rest: String, _ finish: CalendarFinish) throws -> TemporalScene {
        let source = #"{"profile": "calendar.month-folio", "theme": "rounded", "period": "2026-10", \#(rest)}"#
        return try TemporalDiagramEngine.scene(for: DiagramRequest(language: .temporal, source: source), measurer: Metrics(), finish: finish)
    }

    func testLongEntriesBreakInsteadOfFailing() throws {
        let content = #""content": {"2026-10-08": ["Mitgliederversammlung des Kleingartenvereins in der Stadthalle"]}"#
        XCTAssertThrowsError(try scene(content, .plain))
        let texts = try scene(content, .refined).elements.filter { $0.role == .contentBody }
        XCTAssertGreaterThan(texts.count, 1)
        // The text that was cut is still there for a screen reader.
        XCTAssertEqual(texts.first?.accessibilityLabel, "Mitgliederversammlung des Kleingartenvereins in der Stadthalle")
    }

    func testNeighbouringRangesDifferInColour() throws {
        let refined = try scene(#""highlight": {"days": [], "ranges": [["2026-10-05", "2026-10-07"], ["2026-10-08", "2026-10-09"]]}"#, .refined)
        let fills = Set(refined.elements.compactMap { element -> String? in
            if element.role == .highlightRange, case let .rect(_, fill, _, _, _) = element.primitive { fill } else { nil }
        })
        XCTAssertEqual(fills.count, 2)
    }
}
