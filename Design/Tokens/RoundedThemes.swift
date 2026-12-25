import DesignTokensCore
import Foundation

/// The themes `rounded` and `rounded-midnight`: the diagram profile `diagram-rounded-v1` of
/// Swift-Styles as calendar tokens, so that calendars stand next to charts in the same look.
///
/// Paper, ink, lines, the accents, the soft fill and the corner radius are values of the profile.
/// The profile has no quiet text, soft second and third fills or seasons; they are mixed here
/// from its colours. The scale, the spacing and the strokes stay those of A0.
extension DesignTokens.Theme {
    static func rounded(context: String) throws -> Self {
        let profile = DiagramProfile.rounded, bindings = try profile.styleBindings()
        let theme = try profile.resolver().resolvePortable(context: ["theme": context])
        func color(_ role: String) throws -> Mix {
            guard let path = bindings.roleBindings[role], let value = theme.color(path) else { throw DesignTokenError.invalidToken }
            return Mix(value.red, value.green, value.blue)
        }
        let paper = try color("background"), ink = try color("labelColor"), rule = try color("stroke")
        let palette = bindings.categoricalPalette(in: theme).map { Mix($0.red, $0.green, $0.blue) }
        let shape = try bindings.shape(in: theme)
        guard palette.count >= 3, let fill = shape.node?.fill else { throw DesignTokenError.invalidToken }
        let blue = palette[0], green = palette[1], orange = palette[2]
        let cell = paper.mixed(with: ink, 0.06)
        // Text needs 4.5 to 1. The accents have less on white, so words in an accent go towards the ink.
        func readable(_ colour: Mix) -> Mix {
            stride(from: 0.0, through: 1, by: 0.05).lazy.map { colour.mixed(with: ink, $0) }.first { min($0.contrast(paper), $0.contrast(cell)) >= 4.5 } ?? ink
        }
        return Self(paper: paper.hex, ink: ink.hex, muted: ink.mixed(with: paper, 0.38).hex, rule: rule.hex,
                    accent: blue.hex, accentSoft: Mix(fill.red, fill.green, fill.blue).hex,
                    warm: orange.hex, warmSoft: paper.mixed(with: orange, 0.2).hex,
                    secondary: green.hex, secondarySoft: paper.mixed(with: green, 0.2).hex,
                    missing: cell.hex,
                    fontDisplay: "inter/regular@600", fontText: "inter/regular",
                    // Winter, spring, summer, autumn: light enough for text in the ink.
                    season: [paper.mixed(with: blue, 0.35), paper.mixed(with: green, 0.35), paper.mixed(with: orange, 0.2),
                             paper.mixed(with: orange, 0.45)].map(\.hex),
                    accentText: readable(blue).hex, warmText: readable(orange).hex, secondaryText: readable(green).hex,
                    cornerRadius: shape.markRadius)
    }
}

extension DesignTokens.Theme {
    /// Text on a mark in the accent: white from a contrast of 3 on, as Apple does on its blue, else the stronger of paper and ink.
    public var onAccent: String {
        guard let under = Mix(hex: accent) else { return paper }
        if Mix(1, 1, 1).contrast(under) >= 3 { return "#FFFFFF" }
        return [paper, ink].max { (Mix(hex: $0)?.contrast(under) ?? 0) < (Mix(hex: $1)?.contrast(under) ?? 0) } ?? paper
    }
}

/// An sRGB colour between two others.
struct Mix {
    let red, green, blue: Double
    init(_ red: Double, _ green: Double, _ blue: Double) { self.red = red; self.green = green; self.blue = blue }
    init?(hex: String) {
        guard hex.count == 7, hex.first == "#", let value = Int(hex.dropFirst(), radix: 16) else { return nil }
        self.init(Double(value >> 16) / 255, Double(value >> 8 & 255) / 255, Double(value & 255) / 255)
    }

    func mixed(with other: Mix, _ amount: Double) -> Mix {
        Mix(red + (other.red - red) * amount, green + (other.green - green) * amount, blue + (other.blue - blue) * amount)
    }
    var hex: String {
        "#" + [red, green, blue].map { value in
            let digits = String(Int((min(max(value, 0), 1) * 255).rounded()), radix: 16, uppercase: true)
            return digits.count == 1 ? "0" + digits : digits
        }.joined()
    }
    func contrast(_ other: Mix) -> Double {
        func luminance(_ c: Mix) -> Double {
            let linear = [c.red, c.green, c.blue].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return linear[0] * 0.2126 + linear[1] * 0.7152 + linear[2] * 0.0722
        }
        let (a, b) = (luminance(self), luminance(other))
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}
