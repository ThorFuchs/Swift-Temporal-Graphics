// SPDX-License-Identifier: Apache-2.0
import ColorKit
import DiagramKit
import Paint
import TemporalDesign
import TemporalGraphics
import struct TemporalGraphics.SceneTile // DiagramKit 0.4 has one too.

extension TemporalDiagramEngine {
    /// The gradients and patterns of a document style for the three tones of a calendar, at the place of their
    /// palette colour. A pattern that the tile catalogue does not have leaves its tone plain.
    ///
    /// Words stand on the areas of a tone. The strongest shade of a pattern is the soft colour of the tone, and the
    /// colours of a gradient are mixed with the paper until none stands out more than that one.
    nonisolated static func fills(of style: DiagramStyle, theme: DesignTokens.Theme) -> [AnnotationMark: SceneFill] {
        guard let paper = RGBColor(hex: theme.paper) else { return [:] }
        func contrast(_ color: RGBColor) -> Double {
            ColorDifference.contrastRatio(.srgb(color.red, color.green, color.blue), .srgb(paper.red, paper.green, paper.blue))
        }
        func soft(_ color: DiagramColor, within limit: Double) -> String {
            // A fifth is the largest share that the soft colours of a style have.
            for share in stride(from: 0.2, to: 0, by: -0.01) {
                func mix(_ byte: UInt8, _ ground: Double) -> UInt8 { UInt8((255 * ground + (Double(byte) - 255 * ground) * share).rounded()) }
                let hex = DiagramColor(red: mix(color.red, paper.red), green: mix(color.green, paper.green), blue: mix(color.blue, paper.blue)).opaqueHex
                if let mixed = RGBColor(hex: hex), contrast(mixed) <= limit { return hex }
            }
            return theme.paper
        }
        var fills: [AnnotationMark: SceneFill] = [:]
        for (color, (tone, shade)) in zip(ThemeStyle.accents(of: style), [(AnnotationMark.accent, theme.accentSoft), (.secondary, theme.secondarySoft), (.warm, theme.warmSoft)]) {
            guard let index = style.palette.firstIndex(of: color), index < style.fills.count, let strongest = RGBColor(hex: shade) else { continue }
            let limit = contrast(strongest)
            switch style.fills[index] {
            case .plain: break
            case .gradient(let gradient):
                fills[tone] = .gradient(angle: gradient.angle, stops: gradient.stops.map { .init(offset: $0.offset, color: soft($0.color, within: limit)) })
            case .pattern(let pattern):
                guard let tile = try? TileCatalog.bundled().pattern(pattern.name) else { break }
                fills[tone] = SceneTile(tile, TileFill(tile, color: strongest, page: paper, ground: pattern.background.flatMap { RGBColor(hex: soft($0, within: limit)) }, cellWidth: pattern.size)).map(SceneFill.tile)
            }
        }
        return fills
    }
}

extension SceneTile {
    /// One cell of `pattern` in the colours and the size of `fill`.
    init?(_ pattern: TilePattern, _ fill: TileFill) {
        func hex(_ channel: TileChannel) -> String? { try? fill.colors[channel]?.hex() }
        guard let ground = hex(.background) else { return nil }
        self.init(width: fill.cellWidth, height: fill.cellHeight, background: ground,
                  shapes: pattern.shapes(width: fill.cellWidth, height: fill.cellHeight).compactMap { shape in
                      guard let color = hex(shape.channel) else { return nil }
                      let outline: Shape.Outline = switch shape.outline {
                      case .rectangle(let x, let y, let width, let height): .rectangle(x: x, y: y, width: width, height: height)
                      case .ellipse(let x, let y, let rx, let ry): .ellipse(centerX: x, centerY: y, radiusX: rx, radiusY: ry)
                      case .polygon(let points): .polygon(points)
                      }
                      return Shape(outline, color: color)
                  })
    }
}
