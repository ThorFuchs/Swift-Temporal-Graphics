import Foundation
import XCTest
import TemporalCore
import TemporalAstronomy
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalAstroGraphics
import TemporalSVG

private struct WitnessText: TextMeasurer {
    func measure(_ text: String,style: TextStyle) throws -> TextMetrics {
        TextMetrics(width:Double(text.count)*style.size*0.52,ascent:style.size*0.8,descent:style.size*0.2)
    }
}
#if os(Linux)
private struct DigestWitness: SnapshotSHA256 {
    func digest(of bytes: Data) throws -> String {
        let p=Process(),input=Pipe(),output=Pipe()
        p.executableURL=URL(fileURLWithPath:"/usr/bin/sha256sum")
        p.standardInput=input;p.standardOutput=output
        try p.run()
        try input.fileHandleForWriting.write(contentsOf:bytes)
        try input.fileHandleForWriting.close()
        let v=output.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus==0,let digest=String(data:v,encoding:.utf8)?.split(separator:" ").first
        else { throw AstronomicalError.invalidDigest }
        return String(digest)
    }
}
#endif

final class AstroGraphicsTests: XCTestCase {
    private var hasher: any SnapshotSHA256 {
        #if canImport(CryptoKit)
        if #available(macOS 10.15, iOS 13, tvOS 13, watchOS 6, *) { return AppleSnapshotSHA256() }
        fatalError("CryptoKit required")
        #elseif os(Linux)
        return DigestWitness()
        #else
        fatalError("Digest provider required")
        #endif
    }
    private func adapter(_ locale: GregorianPresentationLocale = .enGB,
                         policy: AstroDatePresentation = .sourceReported) throws -> AstroCalendarPresentation {
        try .init(calendar:CalendarEventCatalog.bundled(sha256:hasher),solar:SolarIngressCatalog.bundled(sha256:hasher),
                  presentation:GregorianPresentation(locale:locale),datePolicy:policy)
    }
    func testAnnualMarkConservationAndSeparation() throws {
        let a=try adapter()
        let m=try a.annual(year:2026)
        XCTAssertEqual(m.tracks,AstroVisualTrack.allCases)
        XCTAssertEqual(m.marks.count,105)
        XCTAssertEqual(m.marks.filter{$0.track == .iau}.count,13)
        XCTAssertTrue(m.marks.filter{$0.track == .iau}.allSatisfy{$0.symbol==nil})
        XCTAssertTrue(m.marks.filter{$0.track == .tropical}.allSatisfy{$0.symbol != nil})
        let r=AstroTrackRenderer(tokens:try DesignTokens.atlas(),measurer:WitnessText())
        for theme in ThemeName.allCases {
            let scene=try r.annual(m,bridge:a.presentation.bridge,theme:theme)
            XCTAssertEqual(scene.elements.filter{$0.role == .astroEventGlyph}.count,m.marks.filter{$0.symbol != nil}.count)
            XCTAssertEqual(scene.elements.filter{$0.role == .astroEventLabel || $0.role == .astroEventDate}.count,m.marks.count)
            XCTAssertEqual(scene.elements.filter{$0.role == .astroMonthLabel}.count,12)
        }
    }

    func testAgendaProjectionAndMixedScaleLabels() throws {
        let a=try adapter(.deDE,policy:.local(zoneIdentifier:"Europe/Berlin"))
        let month=try a.agenda(year:2026,month:6,selection:.automatic(.tropicalZodiac))
        XCTAssertTrue(month.marks.contains{$0.track == .tropical && $0.sourceTime.contains("Modell-UTC")})
        XCTAssertTrue(month.marks.contains{$0.track == .lunar && $0.sourceTime.contains("UT/GMT")})
        XCTAssertEqual(month.tracks,[.lunar,.orbit,.tropical])
        let m=try a.agenda(year:2026,month:11,selection:.defaultSelection)
        XCTAssertTrue(m.marks.contains{$0.shortLabel=="Oph" && $0.track == .iau && $0.symbol==nil})
        let r=AstroTrackRenderer(tokens:try DesignTokens.atlas(),measurer:WitnessText())
        let scene=try r.agenda(month,bridge:a.presentation.bridge,theme:.midnight)
        XCTAssertEqual(scene.elements.filter{$0.role == .astroEventLabel}.count,month.marks.count)
        XCTAssertEqual(scene.elements.filter{$0.role == .astroSourceTime}.count,month.marks.count)
        XCTAssertThrowsError(try a.agenda(year:2026,month:6,selection:.explicit(.zodiac(.sidereal(.raman,method:.providerDefined)))))
    }

    #if os(macOS)
    @available(macOS 10.15, *)
    func testLockedSymbolOptInAndActualOutline() throws {
        let regular=try PinnedCoreTextFonts.bundled()
        let style=TextStyle(fontFamily:AstroVisualTokens.symbolFontFamily,size:20,color:"#000000")
        XCTAssertThrowsError(try regular.measure("♈",style:style))
        let fonts=try PinnedCoreTextFonts.bundled(includeAstronomySymbols:true)
        for s in ZodiacSector.allCases {
            XCTAssertGreaterThan(try fonts.measure(s.unicodeSymbol.unqualified,style:style).width,0)
        }
        for p in PrincipalLunarPhase.allCases {
            let symbol=try XCTUnwrap(LunarPhaseSymbol(principal:p).geometricTextSymbol)
            XCTAssertGreaterThan(try fonts.measure(symbol.unqualified,style:style).width,0)
        }
        XCTAssertThrowsError(try fonts.measure("⛎",style:style))
        let a=try adapter()
        let m=try a.annual(year:2026)
        let r=AstroTrackRenderer(tokens:try DesignTokens.atlas(),measurer:fonts)
        let svg=try fonts.renderOutlined(r.annual(m,bridge:a.presentation.bridge,theme:.editorial))
        XCTAssertTrue(svg.contains("TemporalAstroSymbols-Regular"))
        XCTAssertFalse(svg.contains("<text "))
    }
    #endif
}
