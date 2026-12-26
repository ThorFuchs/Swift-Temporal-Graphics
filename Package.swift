// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Swift-Temporal-Graphics",
    // Swift-DiagramKit, below every engine, needs macOS 15 and iOS 18.
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "TemporalCore", targets: ["TemporalCore"]),
        .library(name: "TemporalAstronomy", targets: ["TemporalAstronomy"]),
        .library(name: "TemporalAstroGraphics", targets: ["TemporalAstroGraphics"]),
        .library(name: "TemporalCalendarPresets", targets: ["TemporalCalendarPresets"]),
        .library(name: "TemporalFoundation", targets: ["TemporalFoundation"]),
        .library(name: "TemporalDesign", targets: ["TemporalDesign"]),
        .library(name: "TemporalGraphics", targets: ["TemporalGraphics"]),
        .library(name: "TemporalSVG", targets: ["TemporalSVG"]),
        .library(name: "TemporalDiagrams", targets: ["TemporalDiagrams"]),
        .executable(name: "temporal-specimens", targets: ["TemporalSpecimens"]),
        .executable(name: "temporal-facet-specimens", targets: ["TemporalFacetSpecimens"]),
        .executable(name: "temporal-day-week-specimens", targets: ["TemporalDayWeekSpecimens"]),
        .executable(name: "temporal-fiscal-specimens", targets: ["TemporalFiscalSpecimens"]),
        .executable(name: "temporal-astro-specimens", targets: ["TemporalAstroSpecimens"]),
        .executable(name: "temporal-sheet-specimens", targets: ["TemporalSheetSpecimens"])
    ],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-DiagramKit.git", from: "0.3.5"),
        // The tile patterns of document styles.
        .package(url: "https://github.com/ThorFuchs/Swift-Color.git", from: "0.2.1"),
        // Standard sans (Source Sans 3) for TG10 sheets, from the shared font catalogue.
        .package(url: "https://github.com/ThorFuchs/Swift-Fonts.git", from: "0.3.0"),
        // The diagram profile behind the rounded themes. The same range as every other engine.
        // It includes Swift-Styles 1, so that its first stable release fits this package.
        .package(url: "https://github.com/ThorFuchs/Swift-Styles.git", "0.2.1"..<"2.0.0"),
    ],
    targets: [
        .target(name: "TemporalCore"),
        .target(name: "TemporalAstronomy", dependencies: ["TemporalCore"], resources: [.copy("Resources/CalendarCatalog"), .copy("Resources/SolarCatalog")]),
        .target(name: "TemporalCalendarPresets", dependencies: ["TemporalCore"], resources: [.copy("Resources")]),
        .target(name: "TemporalFoundation", dependencies: ["TemporalCore"]),
        .target(name: "TemporalDesign", dependencies: [.product(name: "DesignTokensCore", package: "Swift-Styles")], path: "Design/Tokens",
                sources: ["TokenSystem.swift", "RoundedThemes.swift", "StyledThemes.swift", "AstroVisualTokens.swift"], resources: [.copy("atlas-tokens.json")]),
        .target(name: "TemporalGraphics", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign",
                                                         .product(name: "DiagramKit", package: "Swift-DiagramKit")]),
        .target(name: "TemporalAstroGraphics", dependencies: ["TemporalCore", "TemporalAstronomy", "TemporalFoundation", "TemporalDesign", "TemporalGraphics"]),
        .target(name: "TemporalSVG", dependencies: ["TemporalGraphics", "TemporalCore", .product(name: "Fonts", package: "Swift-Fonts")], resources: [.copy("Fonts")]),
        .target(name: "TemporalDiagrams", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG",
                                                         "TemporalCalendarPresets", .product(name: "Fonts", package: "Swift-Fonts"),
                                                         .product(name: "ColorKit", package: "Swift-Color"), .product(name: "Paint", package: "Swift-Color"),
                                                         .product(name: "DiagramKit", package: "Swift-DiagramKit")]),
        .executableTarget(name: "TemporalSpecimens", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .executableTarget(name: "TemporalFacetSpecimens", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .executableTarget(name: "TemporalDayWeekSpecimens", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .executableTarget(name: "TemporalFiscalSpecimens", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .executableTarget(name: "TemporalSheetSpecimens", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG", "TemporalCalendarPresets"]),
        .executableTarget(name: "TemporalAstroSpecimens", dependencies: ["TemporalAstroGraphics", "TemporalAstronomy", "TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .testTarget(name: "TemporalAstroGraphicsTests", dependencies: ["TemporalAstroGraphics", "TemporalAstronomy", "TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .testTarget(name: "TemporalAstronomyTests", dependencies: ["TemporalAstronomy", "TemporalCore"], resources: [.copy("Fixtures")]),
        .testTarget(name: "TemporalCoreTests", dependencies: ["TemporalCore"]),
        .testTarget(name: "TemporalCalendarPresetsTests", dependencies: ["TemporalCalendarPresets", "TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .testTarget(name: "TemporalFoundationTests", dependencies: ["TemporalFoundation", "TemporalCore"]),
        .testTarget(name: "TemporalDiagramsTests", dependencies: ["TemporalDiagrams", "TemporalGraphics", "TemporalCore", "TemporalDesign", "TemporalSVG",
                                                                  // Inter, for the rounded themes.
                                                                  .product(name: "FontPackSans", package: "Swift-Fonts"),
                                                                  .product(name: "DiagramKit", package: "Swift-DiagramKit")]),
        .testTarget(name: "TemporalGraphicsTests", dependencies: ["TemporalGraphics", "TemporalDesign", "TemporalSVG", "TemporalCore", "TemporalFoundation"])
    ]
)
