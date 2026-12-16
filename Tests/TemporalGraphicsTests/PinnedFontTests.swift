#if os(macOS) && canImport(CoreText) && canImport(CryptoKit)
import XCTest
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

@available(macOS 10.15, *)
final class PinnedFontTests: XCTestCase {
    func testFontLockRealMetricsAndNoFallback() throws {
        let fonts = try PinnedCoreTextFonts.bundled()
        let style = TextStyle(fontFamily:"Noto Sans, Arial, sans-serif",size:17,color:"#212121")
        let widths = try (0...9).map { try fonts.measure(String($0),style:style).width }
        XCTAssertEqual(widths.min()!,widths.max()!,accuracy:0.00001)
        XCTAssertGreaterThan(widths[0],0)
        XCTAssertThrowsError(try fonts.measure("🦊",style:style))
        let unknown = TextStyle(fontFamily:"Not admitted",size:17,color:"#212121")
        XCTAssertThrowsError(try fonts.measure("December",style:unknown))
    }

    func testRealA0GeometryAndOutlinedOutput() throws {
        let fonts = try PinnedCoreTextFonts.bundled(), tokens = try DesignTokens.atlas()
        let month = try CivilDate(calendarSystem:.gregorianISO,granule:.month(year:2026,month:12))
        let day = try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:2026,month:12,day:16))
        let p = try MonthProjection(month:month,bridge:CalendarBridge(localeIdentifier:"en_US",displayFirstWeekday:.monday))
        let renderer = MonthRenderer(tokens:tokens,measurer:fonts)
        let grid = try renderer.scene(projection:p,profile:.grid,mode:.annotation([day:[.accent,.warm,.secondary]]),theme:.editorial,size:Size(width:800,height:480))
        let gridSVG = try fonts.renderOutlined(grid)
        XCTAssertFalse(gridSVG.contains("<text "))
        XCTAssertTrue(gridSVG.contains("data-font=\"NotoSerif-Regular\""))
        XCTAssertTrue(gridSVG.contains("data-font=\"NotoSans-Regular\""))
        XCTAssertTrue(gridSVG.contains("data-date=\"2026-12-16\""))
        XCTAssertTrue(gridSVG.contains("<polygon"))
        XCTAssertEqual(gridSVG,try fonts.renderOutlined(grid))
        let folio = try renderer.scene(projection:p,profile:.folio,mode:.content([day:"Exhibition\nopening"]),theme:.editorial,size:Size(width:800,height:590))
        let svg = try fonts.renderOutlined(folio)
        XCTAssertTrue(svg.contains("aria-label=\"Exhibition\""))
        XCTAssertTrue(svg.contains("aria-label=\"opening\""))
        XCTAssertThrowsError(try renderer.scene(projection:p,profile:.folio,mode:.content([day:"One\nTwo\nThree"]),theme:.editorial,size:Size(width:800,height:590)))
    }
}
#endif
