import Foundation
import TemporalGraphics
import TemporalCore

/// Portable static SVG exporter. No executable markup, URLs, external assets
/// or raw caller-supplied SVG. Text is escaped in both nodes and attributes.
public enum SVGExporter {
    static func escape(_ value: String) -> String {
        var result = ""
        for character in value {
            switch character {
            case "&": result += "&amp;"
            case "<": result += "&lt;"
            case ">": result += "&gt;"
            case "\"": result += "&quot;"
            case "'": result += "&apos;"
            default: result.append(character)
            }
        }
        return result
    }
    public static func render(_ scene: TemporalScene) -> String {
        serialize(scene) { value,x,baseline,style,tag in
            "<text \(tag) x=\"\(x)\" y=\"\(baseline)\" font-family=\"\(escape(style.fontFamily))\" font-size=\"\(style.size)\" fill=\"\(escape(style.color))\">\(escape(value))</text>"
        }
    }
    static func serialize(_ scene: TemporalScene,
                          text: (String,Double,Double,TextStyle,String) throws -> String) rethrows -> String {
        let w = scene.size.width, h = scene.size.height
        var fiscalAttributes = ""
        if let fiscal = scene.fiscalIdentity {
            let period = fiscal.period, year = period.fiscalYear
            fiscalAttributes = " data-fiscal-start-month=\"\(year.calendar.startMonth)\"" +
                " data-fiscal-start-year=\"\(year.startYear)\"" +
                " data-fiscal-end-year=\"\(year.endYear)\"" +
                " data-fiscal-year-naming=\"\(fiscal.naming.rawValue)\"" +
                " data-fiscal-label-year=\"\(year.labelYear(fiscal.naming))\"" +
                " data-fiscal-period=\"\(period.kind.rawValue)\"" +
                " data-fiscal-period-index=\"\(period.index)\""
        }
        var lines = ["<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(w)\" height=\"\(h)\" viewBox=\"0 0 \(w) \(h)\" role=\"img\"\(fiscalAttributes)>",
                     "<title>\(escape(scene.title))</title>"]
        for element in scene.elements {
            let role = element.role.rawValue
            var tag = "data-role=\"\(role)\""
            if let date = element.anchor, case let .day(y,m,d) = date.granule {
                let mm = m < 10 ? "0\(m)" : String(m)
                let dd = d < 10 ? "0\(d)" : String(d)
                tag += " data-date=\"\(y)-\(mm)-\(dd)\""
            }
            if let date = element.anchor, case let .month(y,m) = date.granule {
                let mm = m < 10 ? "0\(m)" : String(m)
                tag += " data-month=\"\(y)-\(mm)\""
            }
            if let date = element.anchor, case let .week(y,w) = date.granule {
                let ww = w < 10 ? "0\(w)" : String(w)
                tag += " data-iso-week=\"\(y)-W\(ww)\""
            }
            if let label = element.accessibilityLabel { tag += " aria-label=\"\(escape(label))\"" }
            switch element.primitive {
            case let .rect(r,fill,stroke,width,radius):
                if fill == nil && stroke == nil { continue }
                lines.append("<rect \(tag) x=\"\(r.x)\" y=\"\(r.y)\" width=\"\(r.width)\" height=\"\(r.height)\" rx=\"\(radius)\" fill=\"\(escape(fill ?? "none"))\" stroke=\"\(escape(stroke ?? "none"))\" stroke-width=\"\(width)\"/>")
            case let .text(value,x,baseline,style):
                lines.append(try text(value,x,baseline,style,tag))
            case let .circle(x,y,radius,fill):
                lines.append("<circle \(tag) cx=\"\(x)\" cy=\"\(y)\" r=\"\(radius)\" fill=\"\(escape(fill))\"/>")
            case let .polygon(points,fill):
                let coordinates = points.map { "\($0.x),\($0.y)" }.joined(separator:" ")
                lines.append("<polygon \(tag) points=\"\(coordinates)\" fill=\"\(escape(fill))\"/>")
            case let .image(r,image):
                // Nested viewport: the crop fills the rectangle. The bytes are embedded, never linked.
                let c = image.crop
                lines.append("<svg \(tag) x=\"\(r.x)\" y=\"\(r.y)\" width=\"\(r.width)\" height=\"\(r.height)\" viewBox=\"\(c.x) \(c.y) \(c.width) \(c.height)\" preserveAspectRatio=\"none\"><image width=\"\(image.pixelWidth)\" height=\"\(image.pixelHeight)\" href=\"data:\(image.mediaType.rawValue);base64,\(image.data.base64EncodedString())\"/></svg>")
            }
        }
        lines.append("</svg>")
        return lines.joined(separator:"\n") + "\n"
    }
}
