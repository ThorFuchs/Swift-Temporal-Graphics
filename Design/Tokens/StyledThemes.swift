/// Three weights of one family, by their face in the Swift-Fonts catalogue, such as `inter/regular@600`.
public struct ThemeFonts: Hashable, Sendable, Codable {
    /// Running text, the names of weekdays with more emphasis, and titles.
    public let text, medium, display: String

    public init(text: String, medium: String, display: String) {
        self.text = text
        self.medium = medium
        self.display = display
    }

    static let inter = ThemeFonts(text: "inter/regular", medium: "inter/regular@500", display: "inter/regular@600")
}

/// What a document style says about a calendar. A value that is nil keeps that of the theme below.
public struct ThemeStyle: Hashable, Sendable {
    /// The colours as `#RRGGBB`.
    public var paper, ink, rule: String?
    /// The accent, the second and the warm accent, in this order; fewer keep the others of the theme.
    public var accents: [String]
    public var fonts: ThemeFonts?

    public init(paper: String? = nil, ink: String? = nil, rule: String? = nil, accents: [String] = [], fonts: ThemeFonts? = nil) {
        self.paper = paper
        self.ink = ink
        self.rule = rule
        self.accents = accents
        self.fonts = fonts
    }
}

extension DesignTokens {
    /// These tokens with the theme `name` in `style`. The scale, the spacing and the strokes stay.
    ///
    /// Every colour that the style does not name is mixed from those it does, as in the rounded themes. A style
    /// without colours keeps all colours of the theme.
    ///
    /// - Throws: ``DesignTokenError/invalidToken`` for a colour that is not `#RRGGBB`.
    public func styled(_ name: ThemeName, with style: ThemeStyle) throws -> DesignTokens {
        let base = try theme(name)
        func mix(_ hex: String) throws -> Mix {
            guard let colour = Mix(hex: hex) else { throw DesignTokenError.invalidToken }
            return colour
        }
        let fonts = style.fonts ?? base.fonts
        var result = self
        if style.paper == nil, style.ink == nil, style.rule == nil, style.accents.isEmpty {
            result.themes[name.rawValue] = base.with(fonts: fonts)
        } else {
            let paper = try mix(style.paper ?? base.paper)
            // A new paper can hide the ink of the theme, for example a dark one below an ink made for white.
            var ink = try mix(style.ink ?? base.ink)
            if style.ink == nil, ink.contrast(paper) < 4.5 {
                ink = [Mix(0.11, 0.11, 0.12), Mix(0.95, 0.95, 0.97)].max { $0.contrast(paper) < $1.contrast(paper) }!
            }
            var accents = try [base.accent, base.secondary, base.warm].map(mix)
            for (index, hex) in style.accents.prefix(3).enumerated() { accents[index] = try mix(hex) }
            let rule = try style.rule.map(mix) ?? (style.paper == nil && style.ink == nil ? mix(base.rule) : paper.mixed(with: ink, 0.2))
            let mixed = Theme.mixed(paper: paper, ink: ink, rule: rule, accents: accents, accentSoft: paper.mixed(with: accents[0], 0.15),
                                    fonts: fonts ?? ThemeFonts(text: base.fontText, medium: base.fontText, display: base.fontDisplay),
                                    cornerRadius: base.cornerRadius)
            result.themes[name.rawValue] = mixed.with(fonts: fonts)
        }
        try result.validate()
        return result
    }
}

extension DesignTokens.Theme {
    /// The same colours with other faces. Without `fonts` the names of the faces stay.
    func with(fonts: ThemeFonts?) -> Self {
        Self(paper: paper, ink: ink, muted: muted, rule: rule, accent: accent, accentSoft: accentSoft, warm: warm, warmSoft: warmSoft,
             secondary: secondary, secondarySoft: secondarySoft, missing: missing,
             fontDisplay: fonts?.display ?? fontDisplay, fontText: fonts?.text ?? fontText, season: season,
             accentText: accentText, warmText: warmText, secondaryText: secondaryText, cornerRadius: cornerRadius, fonts: fonts)
    }
}

extension Mix {
    /// A colour from `#RRGGBB`, nil for anything else.
    init?(hex: String) {
        guard hex.utf8.count == 7, hex.first == "#", hex.dropFirst().allSatisfy(\.isHexDigit), let value = Int(hex.dropFirst(), radix: 16)
        else { return nil }
        self.init(Double(value >> 16 & 255) / 255, Double(value >> 8 & 255) / 255, Double(value & 255) / 255)
    }
}
