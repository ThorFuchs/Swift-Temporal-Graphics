import XCTest
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

/// Deterministic metrics fixture, proportioned like a grotesque (cap 0.728 em,
/// tabular figures 0.62 em). Not a real font; real fonts are measured on Apple.
private struct SheetFixtureMetrics: SheetTextMeasurer {
    func measure(_ text: String,style: TextStyle) -> TextMetrics {
        let em = text.reduce(0.0) { sum,c in
            sum + (c.isNumber ? 0.62 : c == " " ? 0.26 : c.isUppercase ? 0.70 : c == "." ? 0.27 : 0.55)
        }
        return TextMetrics(width:em*style.size,ascent:style.size*0.97,descent:style.size*0.24)
    }
    func capHeightPerEm(fontFamily: String) -> Double { 0.728 }
}

final class MonthSheetTests: XCTestCase {
    private let measurer = SheetFixtureMetrics()
    private func month(_ y: Int,_ m: Int,locale: String = "de_DE",first: Weekday = .monday) throws -> SheetMonth {
        try SheetMonth(month:CivilDate(calendarSystem:.gregorianISO,granule:.month(year:y,month:m)),
                       bridge:CalendarBridge(localeIdentifier:locale,displayFirstWeekday:first))
    }
    private func solve(_ month: SheetMonth,_ w: Double,_ h: Double,preset: SheetPreset = .compact,
                       medium: SheetMedium = .screen,fitting: SheetFitting = .compensate(maxStage:4)) throws -> MonthSheetLayout {
        try MonthSheetLayout(month:month,preset:preset,medium:medium,size:Size(width:w,height:h),fitting:fitting,
                             measurer:measurer)
    }
    private func weeks(_ m: SheetMonth) -> [Int] { (0..<m.rows).map(m.weekNumber(row:)) }

    func testCalendarSemanticsAndThursdayRule() throws {
        let dec = try month(2026,12)
        XCTAssertEqual(dec.rows,5)
        XCTAssertEqual(weeks(dec),[49,50,51,52,53])
        XCTAssertEqual(try month(2021,2).rows,4)
        XCTAssertEqual(try month(2020,8).rows,6)
        let jan = try month(2021,1)
        XCTAssertEqual(jan.weekNumbers[0].granule,.week(weekYear:2020,week:53))
        XCTAssertEqual(jan.weekAccessibleName(row:0),"Kalenderwoche 53 des Jahres 2020")
        // Sunday start: the row carries the ISO week of its Thursday.
        let sunday = try month(2021,1,locale:"en_US",first:.sunday)
        XCTAssertEqual(sunday.weekdays.first,.sunday)
        XCTAssertEqual(weeks(sunday),[53,1,2,3,4,5])
        XCTAssertEqual(sunday.weekNumberHeading,"Wk")
        XCTAssertEqual(dec.weekdayNames.first,"Montag")
        XCTAssertEqual(dec.monthName,"Dezember")
    }

    func testPrintLegibilityFollowsVisualAngle() throws {
        let wall = try SheetLegibility.of(.print(viewingDistance:1.5),role:.month)
        XCTAssertEqual(wall.uIdeal,24.5,accuracy:0.05)
        XCTAssertEqual(wall.uMin,14.8,accuracy:0.05)
        XCTAssertEqual(wall.uMax,1.6*wall.uIdeal,accuracy:1e-9)
        XCTAssertThrowsError(try SheetLegibility.of(.print(viewingDistance:.nan),role:.month))
    }

    func testCompactSheetReachesIdealWithoutCompensation() throws {
        let layout = try solve(month(2026,12),360,360)
        let g = layout.geometry
        XCTAssertEqual(layout.report.status,.ok)
        XCTAssertEqual(layout.report.stage,0)
        XCTAssertGreaterThanOrEqual(g.u,12.4)
        XCTAssertLessThanOrEqual(g.u,16)
        XCTAssertTrue(SheetPreset.compact.cellRatio.contains(g.cellRatio))
        let last = g.cell(row:4,column:6)
        XCTAssertLessThanOrEqual(last.x+last.width,360+1e-6)
        XCTAssertLessThanOrEqual(last.y+last.height,360+1e-6)
        XCTAssertEqual(g.margins.left,g.margins.right,accuracy:1e-6)
        XCTAssertGreaterThanOrEqual(g.gapX,0.12*g.u)
        // Week column precedes the grid by at least 2 · g_x.
        let column = try XCTUnwrap(g.weekColumn)
        XCTAssertGreaterThanOrEqual(g.gridX-(column.x+column.width),2*g.gapX-1e-6)
    }

    func testRefusePolicyKeepsTheExistingContract() throws {
        let m = try month(2026,12)
        XCTAssertThrowsError(try solve(m,300,300,fitting:.refuse)) { error in
            guard case let .doesNotFit(report) = error as? SheetLayoutError else { return XCTFail("\(error)") }
            XCTAssertEqual(report.status,.bottleneck)
            XCTAssertEqual(report.stage,1)
            XCTAssertNil(report.suggestion)
            XCTAssertFalse(report.deficit.isEmpty)
        }
        let compensated = try solve(m,300,300)
        XCTAssertEqual(compensated.report.status,.ok)
        XCTAssertGreaterThan(compensated.report.stage,0)
        XCTAssertEqual(compensated.geometry.u,12.4,accuracy:1e-9)
    }

    func testCompensationStagesAreOrderedAndReported() throws {
        let m = try month(2026,12)
        var previous = 0
        for width in stride(from:360.0,through:200,by:-20) {
            let layout = try solve(m,width,width)
            XCTAssertGreaterThanOrEqual(layout.report.stage,previous,"\(width)")
            previous = layout.report.stage
            XCTAssertEqual(layout.report.trace.first?.stage,"0")
            if layout.report.stage == 0 {
                XCTAssertEqual(layout.geometry.u,min(layout.report.uStar,16.0),accuracy:1e-6)
            } else if layout.report.stage < 4 {
                XCTAssertEqual(layout.geometry.u,12.4,accuracy:1e-9)
            }
        }
        XCTAssertGreaterThanOrEqual(previous,3)
    }

    func testBottleneckSuggestsTheFallbackPreset() throws {
        XCTAssertThrowsError(try solve(month(2026,12),164,172)) { error in
            guard case let .doesNotFit(report) = error as? SheetLayoutError else { return XCTFail("\(error)") }
            XCTAssertEqual(report.stage,5)
            XCTAssertEqual(report.suggestion,"month-list")
            XCTAssertEqual(report.binding,.width)
            XCTAssertGreaterThan(report.deficit[.width] ?? 0,0)
        }
    }

    func testUStarGrowsWithTheSheet() throws {
        let m = try month(2026,12)
        var last = 0.0
        for width in stride(from:240.0,through:520,by:40) {
            let layout = try solve(m,width,width)
            let free = try XCTUnwrap(layout.report.trace.first).uStar
            XCTAssertGreaterThanOrEqual(free,last-1e-6)
            last = free
        }
        let surplus = try solve(m,900,900)
        XCTAssertEqual(surplus.report.status,.surplus)
        XCTAssertEqual(surplus.geometry.u,16,accuracy:1e-9)
    }

    func testRowModesKeepTheGridTopAcrossASeries() throws {
        var natural6 = SheetPreset.compact; natural6.rows = .natural6
        let feb = try solve(month(2021,2),300,320,preset:natural6)
        let aug = try solve(month(2020,8),300,320,preset:natural6)
        XCTAssertEqual(feb.geometry.referenceRows,6)
        XCTAssertEqual(feb.geometry.drawnRows,4)
        XCTAssertEqual(feb.geometry.gridY,aug.geometry.gridY,accuracy:1e-6)
        XCTAssertEqual(feb.geometry.cellHeight,aug.geometry.cellHeight,accuracy:1e-6)
        XCTAssertGreaterThan(feb.geometry.freeBelowGrid,aug.geometry.freeBelowGrid)
        let fill = try solve(month(2021,2),300,320)
        XCTAssertEqual(fill.geometry.referenceRows,4)
        XCTAssertGreaterThan(fill.geometry.cellHeight,feb.geometry.cellHeight)
        var fixed = SheetPreset.compact; fixed.rows = .fixed6
        XCTAssertEqual(try solve(month(2021,2),300,320,preset:fixed).geometry.drawnRows,6)
    }

    func testWallPrintGivesWayWithWeekdayFormsFirst() throws {
        // A3 portrait, 297 × 420 mm, viewing distance 1.5 m.
        let layout = try solve(month(2026,12),841.89,1190.55,preset:.wallPrint,medium:.print(viewingDistance:1.5))
        XCTAssertEqual(layout.report.status,.ok)
        XCTAssertEqual(layout.geometry.u,24.5,accuracy:0.05)
        XCTAssertEqual(layout.report.weekdayForm,.short)
        XCTAssertEqual(layout.report.reserved,[.weekdays])
        XCTAssertGreaterThanOrEqual(layout.geometry.margins.left,28.35)
    }

    func testLongTitleIsAbbreviatedNotWrapped() throws {
        var big = SheetPreset.compact; big.titleCap = SheetToken(3.0,2.4); big.showsWeekNumbers = false
        let layout = try solve(month(2026,9),240,300,preset:big)
        XCTAssertTrue(layout.report.titleAbbreviated)
        XCTAssertTrue(layout.report.reserved.contains(.title))
        XCTAssertLessThanOrEqual(layout.geometry.title.width,layout.geometry.cellWidth*7+layout.geometry.gapX*6+1e-6)
    }

    func testSceneCarriesIdentityAndAccessibleNames() throws {
        let renderer = MonthSheetRenderer(tokens:try DesignTokens.atlas(),measurer:measurer)
        let m = try month(2021,1)
        let layout = try renderer.layout(month:m,preset:.compact,medium:.screen,size:Size(width:360,height:400),
                                         fitting:.compensate(maxStage:4))
        let day = try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:2021,month:1,day:12))
        let scene = try renderer.scene(layout,mode:.highlight(days:[day],ranges:[]),theme:.modernist)
        let numbers = scene.elements.filter { $0.role == .dayNumber }
        XCTAssertEqual(numbers.count,31)
        XCTAssertEqual(Set(numbers.compactMap(\.anchor)).count,31)
        let sizes = Set(numbers.compactMap { e -> Double? in
            if case let .text(_,_,_,style) = e.primitive { return style.size }; return nil })
        XCTAssertEqual(sizes.count,1)
        let weekdays = scene.elements.filter { $0.role == .weekdayLabel }
        XCTAssertEqual(weekdays.map(\.accessibilityLabel),m.weekdayNames)
        let weeks = scene.elements.filter { $0.role == .weekIdentity && $0.anchor != nil }
        XCTAssertEqual(weeks.first?.accessibilityLabel,"Kalenderwoche 53 des Jahres 2020")
        XCTAssertEqual(scene.elements.filter { $0.role == .highlightSingle }.map(\.anchor),[day])
        // Week number shares the baseline of its row's day numbers.
        guard case let .text(_,_,weekBaseline,_) = weeks[1].primitive,
              case let .text(_,_,dayBaseline,_) = numbers[3].primitive else { return XCTFail() }
        XCTAssertEqual(weekBaseline,dayBaseline,accuracy:1e-9)
        XCTAssertThrowsError(try renderer.scene(layout,mode:.content([:]),theme:.modernist))
    }

    // MARK: TG10c decoration zones

    private typealias D = SheetDecoration

    func testTopBandSitsAboveTitleAndKeepsItsRatio() throws {
        let layout = try solve(month(2026,12),420,520,preset:SheetPreset.compact.decorated(D(band:D.Band(ratio:4))))
        let g = layout.geometry
        let band = try XCTUnwrap(g.band)
        XCTAssertEqual(layout.report.status,.ok)
        XCTAssertEqual(band.ratio,4)
        XCTAssertEqual(band.rect.width/band.rect.height,4,accuracy:1e-9)
        XCTAssertLessThan(band.rect.y+band.rect.height,g.title.baseline-g.title.capHeight)
        XCTAssertLessThan(g.title.baseline,g.gridY)
        XCTAssertEqual(band.rect.x,g.title.x,accuracy:1e-9)
        XCTAssertNil(g.side); XCTAssertNil(g.marker); XCTAssertNil(g.frame)
    }

    func testPrintBandStaysWithinFortyTwoPercent() throws {
        let preset = SheetPreset.wallPrint.decorated(D(band:D.Band(ratio:3)))
        let layout = try solve(month(2026,12),841.89,1190.55,preset:preset,medium:.print(viewingDistance:1.5))
        let band = try XCTUnwrap(layout.geometry.band)
        XCTAssertEqual(layout.report.u,24.5,accuracy:0.05)
        XCTAssertLessThanOrEqual(band.rect.height,0.42*(1190.55-2*28.35))
        XCTAssertFalse(layout.report.reserved.contains(.decoration))
    }

    func testStageThreeCFlattensTheBandAndIsReported() throws {
        let preset = SheetPreset.compact.decorated(D(band:D.Band(ratio:3)))
        let layout = try solve(month(2026,2),520,330,preset:preset)
        XCTAssertTrue(layout.report.reserved.contains(.decoration))
        XCTAssertGreaterThan(try XCTUnwrap(layout.geometry.band).ratio,3)
        XCTAssertTrue(layout.report.trace.contains { $0.stage.hasSuffix("+decoration") })
        // Without decoration the stage-3 trace has no decoration step.
        let plain = try solve(month(2026,2),300,230)
        XCTAssertFalse(plain.report.trace.contains { $0.stage.contains("decoration") })
        XCTAssertThrowsError(try solve(month(2026,2),520,330,preset:preset,fitting:.refuse)) { error in
            guard case let SheetLayoutError.doesNotFit(report) = error else { return XCTFail() }
            XCTAssertEqual(report.status,.bottleneck)
        }
    }

    func testSideImageAndMarkerStayBesideTheBlock() throws {
        let side = try solve(month(2026,4),620,400,preset:SheetPreset.compact.decorated(D(side:D.Side(ratio:2.0/3,edge:.right))))
        let g = side.geometry, zone = try XCTUnwrap(g.side)
        XCTAssertEqual(zone.rect.width/zone.rect.height,2.0/3,accuracy:1e-9)
        XCTAssertGreaterThanOrEqual(zone.rect.x,g.gridX+7*g.cellWidth+6*g.gapX+1.6*g.u-1e-6)
        XCTAssertLessThanOrEqual(zone.rect.x+zone.rect.width,620-g.margins.left+1e-6)
        let marked = try solve(month(2026,3),390,360,preset:SheetPreset.compact.decorated(D(marker:D.Marker())))
        let m = marked.geometry, strip = try XCTUnwrap(m.marker)
        XCTAssertEqual(strip.width,0.7*m.u,accuracy:1e-9)
        XCTAssertEqual(strip.y,m.title.baseline-m.title.capHeight,accuracy:1e-9)
        XCTAssertEqual(strip.y+strip.height,m.gridY+Double(m.referenceRows)*m.cellHeight+Double(m.referenceRows-1)*m.gapY,accuracy:1e-9)
        XCTAssertLessThan(strip.x+strip.width,m.weekColumn!.x)
    }

    func testFourCornersCentreTheTitleAndClearTheCorners() throws {
        let preset = SheetPreset.compact.decorated(D(frame:D.Frame(corners:Set(SheetCorner.allCases))))
        let g = try solve(month(2026,10),460,500,preset:preset).geometry
        let frame = try XCTUnwrap(g.frame)
        XCTAssertTrue(g.titleCentred)
        XCTAssertEqual(frame.corners,[.topLeft,.topRight,.bottomLeft,.bottomRight])
        let q = frame.cornerSize, reach = q/2+0.6*g.u
        XCTAssertGreaterThanOrEqual(g.title.x,frame.centre(of:.topLeft).x+reach-1e-6)
        XCTAssertLessThanOrEqual(g.title.x+g.title.width,frame.centre(of:.topRight).x-reach+1e-6)
        let gridBottom = g.gridY+Double(g.referenceRows)*g.cellHeight+Double(g.referenceRows-1)*g.gapY
        XCTAssertLessThanOrEqual(gridBottom+q/2,frame.centre(of:.bottomLeft).y+1e-6)
        XCTAssertGreaterThanOrEqual(g.margins.left,q/2)
        // One top-right corner keeps the title left.
        let one = try solve(month(2026,10),460,500,preset:SheetPreset.compact.decorated(D(frame:D.Frame(corners:[.topRight])))).geometry
        XCTAssertFalse(one.titleCentred)
    }

    func testPlaceholdersAreMonthSlotsAndDeterministic() throws {
        let renderer = MonthSheetRenderer(tokens:try DesignTokens.atlas(),measurer:measurer)
        let preset = SheetPreset.compact.decorated(D(band:D.Band(ratio:3),side:nil,marker:D.Marker(),
                                                     frame:D.Frame(style:.band,corners:[.bottomRight])))
        let layout = try renderer.layout(month:month(2026,12),preset:preset,medium:.screen,size:Size(width:460,height:600))
        let scene = try renderer.scene(layout,theme:.modernist)
        let zones = scene.elements.filter { $0.role == .imageZone }
        XCTAssertEqual(zones.count,1)
        XCTAssertEqual(zones[0].accessibilityLabel,"Monatsgrafik Dezember 2026 (Platzhalter 3:1)")
        XCTAssertEqual(zones[0].anchor?.granule,.month(year:2026,month:12))
        XCTAssertFalse(scene.elements.filter { $0.role == .markerStrip }.isEmpty)
        XCTAssertFalse(scene.elements.filter { $0.role == .cornerOrnament }.isEmpty)
        XCTAssertEqual(SVGExporter.render(scene),SVGExporter.render(try renderer.scene(layout,theme:.modernist)))
        // Placeholders stay inside their zone.
        guard case let .rect(r,_,_,_,_) = zones[0].primitive else { return XCTFail() }
        for e in scene.elements where e.role == .imagePlaceholder {
            if case let .polygon(points,_) = e.primitive {
                XCTAssertTrue(points.allSatisfy { $0.x >= r.x-0.01 && $0.x <= r.x+r.width+0.01 && $0.y >= r.y-0.01 && $0.y <= r.y+r.height+0.01 })
            }
        }
        // English slot name and a side ratio label.
        let en = try renderer.layout(month:month(2026,4,locale:"en_GB"),preset:SheetPreset.compact.decorated(D(side:D.Side(ratio:2.0/3))),
                                     medium:.screen,size:Size(width:620,height:400))
        let label = try renderer.scene(en,theme:.modernist).elements.first { $0.role == .imageZone }?.accessibilityLabel
        XCTAssertEqual(label,"Month artwork April 2026 (Placeholder 2:3)")
        // Undecorated sheets draw no zones.
        let plain = try renderer.scene(try renderer.layout(month:month(2026,12),preset:.compact,medium:.screen,
                                                           size:Size(width:360,height:360)),theme:.modernist)
        XCTAssertTrue(plain.elements.allSatisfy { ![.imageZone,.imagePlaceholder,.markerStrip,.sheetFrame,.cornerOrnament].contains($0.role) })
    }

    // MARK: TG10c month artwork

    /// PNG signature and IHDR only: enough for the header reader, never decoded here.
    private func pngHeader(_ w: Int,_ h: Int) -> Data {
        func be32(_ v: Int) -> [UInt8] { [UInt8(v >> 24 & 0xff),UInt8(v >> 16 & 0xff),UInt8(v >> 8 & 0xff),UInt8(v & 0xff)] }
        var bytes: [UInt8] = [0x89,0x50,0x4E,0x47,0x0D,0x0A,0x1A,0x0A]
        bytes += be32(13); bytes += [0x49,0x48,0x44,0x52]
        bytes += be32(w); bytes += be32(h); bytes += [8,2,0,0,0]
        return Data(bytes)
    }
    /// SOI, an APP0 segment, then SOF0 with height 724 and width 2172.
    private let jpegHeader = Data([0xFF,0xD8,0xFF,0xE0,0x00,0x04,0x4A,0x46,
                                   0xFF,0xC0,0x00,0x11,0x08,0x02,0xD4,0x08,0x7C,0x03,0x01,0x22,0x00])

    func testArtworkReadsItsHeaderAndCropsAroundTheFocalPoint() throws {
        let jpeg = try SheetArtwork(data:jpegHeader)
        XCTAssertEqual(jpeg.mediaType,.jpeg)
        XCTAssertEqual([jpeg.pixelWidth,jpeg.pixelHeight],[2172,724])
        XCTAssertEqual(try jpeg.crop(for:3),Rect(x:0,y:0,width:2172,height:724))
        // 4:1 zone: full width, height cut around the focal point.
        let low = try SheetArtwork(data:jpegHeader,focalPoint:Point(x:0.5,y:1))
        XCTAssertEqual(try low.crop(for:4),Rect(x:0,y:724-543,width:2172,height:543))
        // 2:1 zone from the left edge of the picture.
        let left = try SheetArtwork(data:jpegHeader,focalPoint:Point(x:0,y:0.5))
        XCTAssertEqual(try left.crop(for:2).x,0)
        XCTAssertEqual(try left.crop(for:2).width,1448,accuracy:1e-9)
        // A 3:1 banner in a 1:1 side zone would lose two thirds: refused, not stretched.
        XCTAssertEqual(jpeg.recompositionLoss(for:1),2.0/3,accuracy:1e-12)
        XCTAssertThrowsError(try jpeg.crop(for:1))
        XCTAssertThrowsError(try SheetArtwork(data:Data("GIF89a".utf8)))
        XCTAssertThrowsError(try SheetArtwork(data:jpegHeader,focalPoint:Point(x:1.5,y:0)))
        let png = try SheetArtwork(data:pngHeader(600,200))
        XCTAssertEqual(png.mediaType,.png); XCTAssertEqual(png.aspectRatio,3)
    }

    func testArtworkTakesTheSlotInsteadOfThePlaceholder() throws {
        let renderer = MonthSheetRenderer(tokens:try DesignTokens.atlas(),measurer:measurer)
        let layout = try renderer.layout(month:month(2026,12),preset:SheetPreset.compact.decorated(D(band:D.Band(ratio:3))),
                                         medium:.screen,size:Size(width:420,height:520))
        let art = try SheetArtwork(data:pngHeader(600,200),title:"Immergrüner Winter",identity:"motif.12")
        let scene = try renderer.scene(layout,theme:.modernist,artwork:[.band:art])
        XCTAssertTrue(scene.elements.allSatisfy { $0.role != .imagePlaceholder })
        let zones = scene.elements.filter { $0.role == .imageZone }
        XCTAssertEqual(zones.count,1)
        XCTAssertEqual(zones[0].accessibilityLabel,"Monatsgrafik Dezember 2026: Immergrüner Winter")
        guard case let .image(rect,image) = zones[0].primitive else { return XCTFail() }
        XCTAssertEqual(rect,layout.geometry.band?.rect)
        XCTAssertEqual(image.crop,Rect(x:0,y:0,width:600,height:200))
        let svg = SVGExporter.render(scene)
        XCTAssertTrue(svg.contains("viewBox=\"0.0 0.0 600.0 200.0\" preserveAspectRatio=\"none\"><image width=\"600\" height=\"200\" href=\"data:image/png;base64,"))
        XCTAssertTrue(svg.contains("data-role=\"image-zone\" data-month=\"2026-12\""))
        // A side zone of 1:1 refuses the 3:1 banner.
        let side = try renderer.layout(month:month(2026,12),preset:SheetPreset.compact.decorated(D(side:D.Side(ratio:1))),
                                       medium:.screen,size:Size(width:620,height:400))
        XCTAssertThrowsError(try renderer.scene(side,theme:.modernist,artwork:[.side:art])) { error in
            XCTAssertEqual(error as? GraphicsError,.artworkDoesNotFit)
        }
    }
}
