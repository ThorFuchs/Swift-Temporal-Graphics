import Foundation

public enum DesignTokenError: Error, Equatable, Sendable {
    case unsupportedSchema, missingTheme, invalidToken
}

public enum ThemeName: String, CaseIterable, Sendable {
    case editorial, modernist, botanical, midnight, monochrome
}
public struct DesignTokens: Sendable {
    public struct FoundationTokens: Sendable, Decodable {
        public struct Space: Sendable, Decodable {
            public let xs, sm, md, lg, xl, xxl: Double
        }
        public struct Stroke: Sendable, Decodable {
            public let hairline, normal, strong: Double
        }
        public struct Radius: Sendable, Decodable {
            public let none, small, medium: Double
        }
        public struct TypeScale: Sendable, Decodable {
            public let hero, title, subtitle, period, day, smallDay, weekday, body, caption, minimum: Double
        }
        public struct Layout: Sendable, Decodable {
            public let margin, header, footer: Double
            public let annotationCapacity: Int
            public let contentInset, minimumContentBody: Double
        }
        public let space: Space
        public let stroke: Stroke
        public let radius: Radius
        public let type: TypeScale
        public let layout: Layout
    }
    public struct Theme: Sendable, Decodable {
        public let paper, ink, muted, rule, accent, accentSoft, warm, warmSoft, secondary, secondarySoft, missing: String
        public let fontDisplay, fontText: String
        public let season: [String]
    }
    // The root is constructed only from the validated bundled artifact;
    // a caller cannot bypass validation through public Decodable conformance.
    private struct Resource: Decodable {
        let schemaVersion: Int
        let revision: String
        let foundation: FoundationTokens
        let themes: [String: Theme]
    }
    public let schemaVersion: Int
    public let revision: String
    public let foundation: FoundationTokens
    public let themes: [String: Theme]

    /// The original A0 design artifact is the sole token resource.
    public static func atlas() throws -> Self {
        guard let url = Bundle.module.url(forResource:"atlas-tokens",withExtension:"json")
        else { throw DesignTokenError.invalidToken }
        let source = try JSONDecoder().decode(Resource.self,from:Data(contentsOf:url))
        let result = Self(schemaVersion:source.schemaVersion,revision:source.revision,foundation:source.foundation,themes:source.themes)
        try result.validate()
        return result
    }
    public func theme(_ name: ThemeName) throws -> Theme {
        guard let result = themes[name.rawValue] else { throw DesignTokenError.missingTheme }
        return result
    }
    private func validate() throws {
        guard schemaVersion == 1, revision == "A0" else { throw DesignTokenError.unsupportedSchema }
        let f = foundation
        let positive = [f.space.xs,f.space.sm,f.space.md,f.space.lg,f.space.xl,f.space.xxl,
                        f.stroke.hairline,f.stroke.normal,f.stroke.strong,f.radius.small,f.radius.medium,
                        f.type.hero,f.type.title,f.type.subtitle,f.type.period,f.type.day,f.type.smallDay,
                        f.type.weekday,f.type.body,f.type.caption,f.type.minimum,
                        f.layout.margin,f.layout.header,f.layout.footer,f.layout.contentInset,f.layout.minimumContentBody]
        guard positive.allSatisfy({ $0.isFinite && $0 > 0 }),
              f.radius.none == 0, f.layout.annotationCapacity == 3,
              [f.type.title,f.type.day,f.type.weekday,f.type.body].allSatisfy({ $0 >= f.type.minimum }),
              Set(themes.keys) == Set(ThemeName.allCases.map(\.rawValue))
        else { throw DesignTokenError.invalidToken }
        for theme in themes.values {
            let colors = [theme.paper,theme.ink,theme.muted,theme.rule,theme.accent,theme.accentSoft,
                          theme.warm,theme.warmSoft,theme.secondary,theme.secondarySoft,theme.missing] + theme.season
            guard theme.season.count == 4, colors.allSatisfy(Self.isHexColor),
                  !theme.fontDisplay.isEmpty, !theme.fontText.isEmpty else { throw DesignTokenError.invalidToken }
        }
    }
    private static func isHexColor(_ value: String) -> Bool {
        let bytes = Array(value.utf8)
        return bytes.count == 7 && bytes.first == 35 && bytes.dropFirst().allSatisfy {
            (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0)
        }
    }
}
