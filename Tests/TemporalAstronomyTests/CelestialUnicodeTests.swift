import XCTest
import TemporalAstronomy

final class CelestialUnicodeTests: XCTestCase {
    private func scalars(_ string: String?) -> [UInt32]? {
        string.map { $0.unicodeScalars.map(\.value) }
    }

    func testPrincipalGeometricTextAndAllEightPictographs() {
        let cases = LunarPhaseSymbol.allCases
        XCTAssertEqual(cases.count,8)
        XCTAssertEqual(cases.map { $0.pictograph.scalar.value },Array(0x1F311...0x1F318))
        for phase in cases {
            let pictograph = phase.pictograph
            let code = pictograph.scalar.value
            XCTAssertEqual(scalars(pictograph.unqualified),[code])
            if phase == .fullMoon {
                XCTAssertEqual(scalars(pictograph.text),[code,0xFE0E])
                XCTAssertEqual(scalars(pictograph.emoji),[code,0xFE0F])
            } else {
                XCTAssertNil(pictograph.text)
                XCTAssertEqual(scalars(pictograph.emoji),[code])
            }
            if phase.principal == nil { XCTAssertNil(phase.geometricTextSymbol) }
        }
        let principal = PrincipalLunarPhase.allCases.map { LunarPhaseSymbol(principal:$0) }
        XCTAssertEqual(principal.compactMap(\.principal),PrincipalLunarPhase.allCases)
        XCTAssertEqual(principal.compactMap { $0.geometricTextSymbol?.scalar.value },
                       [0x25CF,0x25D0,0x25CB,0x25D1])
        for phase in principal {
            XCTAssertEqual(phase.geometricTextSymbol?.text,phase.geometricTextSymbol?.unqualified)
            XCTAssertNil(phase.geometricTextSymbol?.emoji)
        }
    }

    func testZodiacStandardPresentationSequences() {
        XCTAssertEqual(ZodiacSector.allCases.map { $0.unicodeSymbol.scalar.value },Array(0x2648...0x2653))
        for sector in ZodiacSector.allCases {
            let symbol = sector.unicodeSymbol
            XCTAssertEqual(scalars(symbol.text),[symbol.scalar.value,0xFE0E])
            XCTAssertEqual(scalars(symbol.emoji),[symbol.scalar.value,0xFE0F])
        }
    }

    func testConstellationIdentityRemainsSeparateFromAssociatedGlyph() {
        let supported = IAUConstellation.allCases.filter { $0.associatedZodiacSymbol != nil }
        XCTAssertEqual(Set(supported),IAUConstellation.conventionalSolarPath)
        XCTAssertEqual(supported.count,13)
        XCTAssertEqual(Set(supported.compactMap { $0.associatedZodiacSymbol?.scalar.value }),
                       Set(Array(UInt32(0x2648)...UInt32(0x2653)) + [0x26CE]))
        XCTAssertEqual(scalars(IAUConstellation.ophiuchus.associatedZodiacSymbol?.text),[0x26CE,0xFE0E])
        XCTAssertEqual(IAUConstellation.ophiuchus.rawValue,"Oph")
        XCTAssertNil(IAUConstellation.orion.associatedZodiacSymbol)
        XCTAssertEqual(ZodiacSector.allCases.count,12)
        XCTAssertEqual(IAUConstellation.allCases.count,88)
    }
}
