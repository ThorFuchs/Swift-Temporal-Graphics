// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Swift-Temporal-Graphics",
    products: [
        .library(name: "TemporalCore", targets: ["TemporalCore"]),
        .library(name: "TemporalFoundation", targets: ["TemporalFoundation"]),
        .library(name: "TemporalDesign", targets: ["TemporalDesign"]),
        .library(name: "TemporalGraphics", targets: ["TemporalGraphics"]),
        .library(name: "TemporalSVG", targets: ["TemporalSVG"])
    ],
    targets: [
        .target(name: "TemporalCore"),
        .target(name: "TemporalFoundation", dependencies: ["TemporalCore"]),
        .target(name: "TemporalDesign", path: "Design/Tokens",
                sources: ["TokenSystem.swift"], resources: [.copy("atlas-tokens.json")]),
        .target(name: "TemporalGraphics", dependencies: ["TemporalCore", "TemporalFoundation", "TemporalDesign"]),
        .target(name: "TemporalSVG", dependencies: ["TemporalGraphics", "TemporalCore"]),
        .testTarget(name: "TemporalCoreTests", dependencies: ["TemporalCore"]),
        .testTarget(name: "TemporalFoundationTests", dependencies: ["TemporalFoundation", "TemporalCore"]),
        .testTarget(name: "TemporalGraphicsTests", dependencies: ["TemporalGraphics", "TemporalDesign", "TemporalSVG", "TemporalCore", "TemporalFoundation"])
    ]
)
