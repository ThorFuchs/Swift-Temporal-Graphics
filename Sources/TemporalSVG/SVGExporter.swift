import TemporalGraphics
import TemporalCore

/// Portable static SVG exporter. No executable markup, URLs, external assets
/// or raw caller-supplied SVG. Text is escaped in both nodes and attributes.
public enum SVGExporter {
    private static func escape(_ value: String) -> String {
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
        let w = scene.size.width, h = scene.size.height
        var lines = ["<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 \(w) \(h)\" role=\"img\">",
                     "<title>\(escape(scene.title))</title>"]
        for element in scene.elements {
            let role = element.role.rawValue
            var tag = "data-role=\"\(role)\""
            if let date = element.anchor, case let .day(y,m,d) = date.granule {
                let mm = m < 10 ? "0\(m)" : String(m)
                let dd = d < 10 ? "0\(d)" : String(d)
                tag += " data-date=\"\(y)-\(mm)-\(dd)\""
            }
            switch element.primitive {
            case let .rect(r,fill,stroke,width,radius):
                if fill == nil && stroke == nil { continue }
                lines.append("<rect \(tag) x=\"\(r.x)\" y=\"\(r.y)\" width=\"\(r.width)\" height=\"\(r.height)\" rx=\"\(radius)\" fill=\"\(escape(fill ?? "none"))\" stroke=\"\(escape(stroke ?? "none"))\" stroke-width=\"\(width)\"/>")
            case let .text(value,x,baseline,style):
                lines.append("<text \(tag) x=\"\(x)\" y=\"\(baseline)\" font-family=\"\(escape(style.fontFamily))\" font-size=\"\(style.size)\" fill=\"\(escape(style.color))\">\(escape(value))</text>")
            case let .circle(x,y,radius,fill):
                lines.append("<circle \(tag) cx=\"\(x)\" cy=\"\(y)\" r=\"\(radius)\" fill=\"\(escape(fill))\"/>")
            }
        }
        lines.append("</svg>")
        return lines.joined(separator:"\n") + "\n"
    }
}
