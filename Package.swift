// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Swift-Temporal-Graphics",
    products: [
        .library(name: "TemporalCore", targets: ["TemporalCore"]),
        .library(name: "TemporalAstronomy", targets: ["TemporalAstronomy"]),
        .library(name: "TemporalAstroGraphics", targets: ["TemporalAstroGraphics"]),
        .library(name: "TemporalCalendarPresets", targets: ["TemporalCalendarPresets"]),
        .library(name: "TemporalFoundation", targets: ["TemporalFoundation"]),
        .library(name: "TemporalDesign", targets: ["TemporalDesign"]),
        .library(name: "TemporalGraphics", targets: ["TemporalGraphics"]),
        .library(name: "TemporalSVG", targets: ["TemporalSVG"]),
        .executable(name: "temporal-specimens", targets: ["TemporalSpecimens"]),
        .executable(name: "temporal-facet-specimens", targets: ["TemporalFacetSpecimens"]),
        .executable(name: "temporal-day-week-specimens", targets: ["TemporalDayWeekSpecimens"]),
        .executable(name: "temporal-fiscal-specimens", targets: ["TemporalFiscalSpecimens"]),
        .executable(name: "temporal-astro-specimens", targets: ["TemporalAstroSpecimens"])
    ],
    targets: [
        .target(name: "TemporalCore"),
        .target(name: "TemporalAstronomy", dependencies: ["TemporalCore"], resources: [.copy("Resources/CalendarCatalog"), .copy("Resources/SolarCatalog")]),
        .target(name: "TemporalCalendarPresets", dependencies: ["TemporalCore"], resources: [.copy("Resources")]),
        .target(name: "TemporalFoundation", dependencies: ["TemporalCore"]),
        .target(name: "TemporalDesign", path: "Design/Tokens",
                sources: ["TokenSystem.swift", "AstroVisualTokens.swift"], resources: [.copy("atlas-tokens.json")]),
        .target(name: "TemporalGraphics", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign"]),
        .target(name: "TemporalAstroGraphics", dependencies: ["TemporalCore", "TemporalAstronomy", "TemporalFoundation", "TemporalDesign", "TemporalGraphics"]),
        .target(name: "TemporalSVG", dependencies: ["TemporalGraphics", "TemporalCore"], resources: [.copy("Fonts")]),
        .executableTarget(name: "TemporalSpecimens", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .executableTarget(name: "TemporalFacetSpecimens", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .executableTarget(name: "TemporalDayWeekSpecimens", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .executableTarget(name: "TemporalFiscalSpecimens", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .executableTarget(name: "TemporalAstroSpecimens", dependencies: ["TemporalAstroGraphics", "TemporalAstronomy", "TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .testTarget(name: "TemporalAstroGraphicsTests", dependencies: ["TemporalAstroGraphics", "TemporalAstronomy", "TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .testTarget(name: "TemporalAstronomyTests", dependencies: ["TemporalAstronomy", "TemporalCore"], resources: [.copy("Fixtures")]),
        .testTarget(name: "TemporalCoreTests", dependencies: ["TemporalCore"]),
        .testTarget(name: "TemporalCalendarPresetsTests", dependencies: ["TemporalCalendarPresets", "TemporalCore", "TemporalFoundation", "TemporalDesign", "TemporalGraphics", "TemporalSVG"]),
        .testTarget(name: "TemporalFoundationTests", dependencies: ["TemporalFoundation", "TemporalCore"]),
        .testTarget(name: "TemporalGraphicsTests", dependencies: ["TemporalGraphics", "TemporalDesign", "TemporalSVG", "TemporalCore", "TemporalFoundation"])
    ]
)
