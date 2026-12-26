// SPDX-License-Identifier: Apache-2.0
import DiagramKit
import Fonts
import TemporalDesign

/// The document style of a request as calendar tokens.
extension TemporalDiagramEngine {
    /// The tokens a request draws with. A `theme` in the document wins over the style of the request.
    nonisolated static func styledTokens(for request: DiagramRequest, spec: TemporalDiagramSpec) throws(DiagramError) -> DesignTokens {
        let tokens = try tokens.get()
        guard spec.theme == nil, let style = request.style, !style.isEmpty else { return tokens }
        do {
            try style.validate()
            return try tokens.styled(spec.theme(for: request.appearance), with: ThemeStyle(style, fonts: styleFonts(for: style)))
        } catch let error as DiagramError {
            throw error
        } catch {
            throw .invalidOptions("the document style cannot be read: \(error)")
        }
    }

    /// The catalogue faces of the style's family, nil when Swift-Fonts has none in this process.
    nonisolated static func styleFonts(for style: DiagramStyle?) -> ThemeFonts? {
        guard let name = style?.fontFamily?.lowercased(), let catalog = try? FontCatalog.bundled(),
              let entry = catalog.entries.first(where: { $0.displayName.lowercased() == name || $0.familyID.rawValue == name }),
              case let .runtime(family, _) = catalog.lookup(.familyID(entry.familyID)) else { return nil }
        return ThemeFonts(family)
    }
}

extension ThemeStyle {
    init(_ style: DiagramStyle, fonts: ThemeFonts?) {
        self.init(paper: style.background?.opaqueHex, ink: style.ink?.opaqueHex, rule: style.lineColor?.opaqueHex,
                  accents: Self.accents(of: style).map(\.opaqueHex), fonts: fonts)
    }

    /// Up to three tones. The accent of a document style is the first series; the palette then goes on with others.
    static func accents(of style: DiagramStyle) -> [DiagramColor] {
        var accents = [style.accent].compactMap { $0 }
        accents += style.palette.filter { !accents.contains($0) }
        return Array(accents.prefix(3))
    }
}

extension ThemeFonts {
    /// The upright faces of `family` closest to 400, 500 and 600, as instances of one file where it is variable.
    init?(_ family: FontRuntimeFamily) {
        let upright = family.faces.filter { $0.style == .upright && $0.faceIndex == 0 }
        func face(_ weight: Int) -> String? {
            if let variable = upright.first(where: { face in
                face.variationAxes.contains { $0.tag == "wght" && ($0.minimum...$0.maximum).contains(Double(weight)) }
            }) {
                return weight == variable.weight ? variable.faceID.rawValue : "\(variable.faceID.rawValue)@\(weight)"
            }
            return upright.min { (abs($0.weight - weight), $0.weight) < (abs($1.weight - weight), $1.weight) }?.faceID.rawValue
        }
        guard let text = face(400), let medium = face(500), let display = face(600) else { return nil }
        self.init(text: text, medium: medium, display: display)
    }
}
