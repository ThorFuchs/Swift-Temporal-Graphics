#if canImport(CoreText) && canImport(CryptoKit)
import Foundation
import CoreGraphics
import CoreText
import CryptoKit
import TemporalGraphics

public enum FontQualificationError: Error, Equatable, Sendable {
    case missingResource, invalidLock, hashMismatch, unsupportedStack, invalidFont
    case unadmittedGlyphRun, missingOutline, invalidMetrics
}

/// F0 exact bundled fonts. No process-global font registration, installed-font
/// lookup or inferred substitution. Every run must retain the locked face.
/// This is both the measuring provider and the path export provider.
@available(macOS 10.15, iOS 13, tvOS 13, watchOS 6, *)
public struct PinnedCoreTextFonts: TextMeasurer {
    private struct Lock: Decodable {
        struct Face: Decodable {
            let file, postScriptName, version, sha256: String
            let bytes: Int
        }
        let schemaVersion: Int
        let faces: [String:Face]
    }
    private struct Face: Sendable {
        let name: String
        let data: Data
        let hash: String
    }
    private struct Shape {
        let metrics: TextMetrics
        let path: CGPath
        let name,hash: String
    }
    private let sans,serif: Face
    private let astronomy: Face?
    private struct AstroLock: Decodable {
        let schemaVersion,bytes: Int
        let file,postScriptName,sha256: String
        let scalars: [String]
    }

    public static func bundled(includeAstronomySymbols: Bool = false) throws -> Self {
        guard let directory = Bundle.module.url(forResource:"Fonts",withExtension:nil)
        else { throw FontQualificationError.missingResource }
        let lock = try JSONDecoder().decode(Lock.self,from:Data(contentsOf:directory.appendingPathComponent("font-lock.json")))
        guard lock.schemaVersion == 1, Set(lock.faces.keys) == Set(["sans","serif"])
        else { throw FontQualificationError.invalidLock }
        func load(_ key: String,_ name: String) throws -> Face {
            guard let item = lock.faces[key], item.file == name+".ttf", item.postScriptName == name, item.version == "2.004"
            else { throw FontQualificationError.invalidLock }
            let data = try Data(contentsOf:directory.appendingPathComponent(item.file))
            let hash = SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()
            guard data.count == item.bytes, hash == item.sha256 else { throw FontQualificationError.hashMismatch }
            guard let source = CGDataProvider(data:data as CFData), let font = CGFont(source),
                  let actual = font.postScriptName, actual as String == name else { throw FontQualificationError.invalidFont }
            return Face(name:name,data:data,hash:hash)
        }
        var astro: Face?
        if includeAstronomySymbols {
            let item = try JSONDecoder().decode(AstroLock.self,from:Data(contentsOf:directory.appendingPathComponent("astro-symbol-lock.json")))
            let expected = "1e2d277752718b3e378dd14cf3ecb56b4f0b3be26466d00f65530f2997c30c6e"
            guard item.schemaVersion == 1,item.file == "TemporalAstroSymbols-Regular.ttf",
                  item.postScriptName == "TemporalAstroSymbols-Regular",item.sha256 == expected,item.bytes == 19132,item.scalars.count == 16
            else { throw FontQualificationError.invalidLock }
            let data = try Data(contentsOf:directory.appendingPathComponent(item.file))
            let hash = SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()
            guard hash == expected,data.count == item.bytes else { throw FontQualificationError.hashMismatch }
            guard let source = CGDataProvider(data:data as CFData),let font = CGFont(source),
                  let name = font.postScriptName,name as String == item.postScriptName else { throw FontQualificationError.invalidFont }
            astro = Face(name:item.postScriptName,data:data,hash:hash)
        }
        return try Self(sans:load("sans","NotoSans-Regular"),serif:load("serif","NotoSerif-Regular"),astronomy:astro)
    }

    private func shape(_ text: String,style: TextStyle) throws -> Shape {
        if style.fontFamily == "Temporal Astro Symbols" {
            return try shapeAstronomy(text,style:style)
        }
        let face: Face
        switch style.fontFamily {
        case "Noto Sans, Arial, sans-serif": face = sans
        case "Noto Serif, Georgia, serif": face = serif
        default: throw FontQualificationError.unsupportedStack
        }
        guard style.size.isFinite, style.size > 0, style.size <= 1_000,
              !text.isEmpty,text.utf8.count <= 4_096,
              !text.unicodeScalars.contains(where:{$0.value < 32 || (0x7f...0x9f).contains($0.value)})
        else { throw FontQualificationError.invalidMetrics }
        guard let source = CGDataProvider(data:face.data as CFData),let graphicsFont = CGFont(source)
        else { throw FontQualificationError.invalidFont }
        let font = CTFontCreateWithGraphicsFont(graphicsFont,CGFloat(style.size),nil,nil)
        let string = NSAttributedString(string:text,attributes:[NSAttributedString.Key(kCTFontAttributeName as String):font])
        let line = CTLineCreateWithAttributedString(string as CFAttributedString)
        let path = CGMutablePath()
        let runs = CTLineGetGlyphRuns(line) as! [CTRun]
        guard !runs.isEmpty else { throw FontQualificationError.missingOutline }
        for run in runs {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            guard let raw = attributes[kCTFontAttributeName], CFGetTypeID(raw as CFTypeRef) == CTFontGetTypeID()
            else { throw FontQualificationError.unadmittedGlyphRun }
            let actual = raw as! CTFont
            guard CTFontCopyPostScriptName(actual) as String == face.name,
                  CTFontGetSize(actual) == CTFontGetSize(font),
                  !CTRunGetStatus(run).contains(.rightToLeft), CTRunGetTextMatrix(run).isIdentity
            else { throw FontQualificationError.unadmittedGlyphRun }
            // Same-name system fonts cannot silently substitute different outline,
            // cmap or metric tables. F0 is TrueType and these tables are required.
            for tag in [0x676c7966,0x6c6f6361,0x636d6170,0x686d7478,0x68656164] as [CTFontTableTag] {
                guard let a = CTFontCopyTable(actual,tag,[]), let b = CTFontCopyTable(font,tag,[]), CFEqual(a,b)
                else { throw FontQualificationError.unadmittedGlyphRun }
            }
            let count = CTRunGetGlyphCount(run)
            var glyphs = Array(repeating:CGGlyph(0),count:count)
            var positions = Array(repeating:CGPoint.zero,count:count)
            CTRunGetGlyphs(run,CFRange(location:0,length:0),&glyphs)
            CTRunGetPositions(run,CFRange(location:0,length:0),&positions)
            for i in glyphs.indices {
                var glyph = glyphs[i]
                guard glyph != 0, positions[i].x.isFinite,positions[i].y.isFinite
                else { throw FontQualificationError.unadmittedGlyphRun }
                if let outline = CTFontCreatePathForGlyph(actual,glyph,nil), !outline.isEmpty {
                    path.addPath(outline,transform:CGAffineTransform(translationX:positions[i].x,y:positions[i].y))
                } else {
                    let bounds = CTFontGetBoundingRectsForGlyphs(actual,.horizontal,&glyph,nil,1)
                    guard bounds.isEmpty else { throw FontQualificationError.missingOutline }
                }
            }
        }
        guard !path.isEmpty else { throw FontQualificationError.missingOutline }
        var ascent: CGFloat = 0, descent: CGFloat = 0
        let advance = CTLineGetTypographicBounds(line,&ascent,&descent,nil)
        let bounds = path.boundingBoxOfPath
        let left = max(0,-Double(bounds.minX))
        let metrics = TextMetrics(width:max(advance,Double(bounds.maxX))+left,
                                  ascent:max(Double(ascent),Double(bounds.maxY)),
                                  descent:max(Double(descent),-Double(bounds.minY)),leadingOverhang:left)
        guard [metrics.width,metrics.ascent,metrics.descent,metrics.leadingOverhang].allSatisfy({$0.isFinite && $0 >= 0}),
              [bounds.minX,bounds.minY,bounds.maxX,bounds.maxY].allSatisfy({$0.isFinite})
        else { throw FontQualificationError.invalidMetrics }
        return Shape(metrics:metrics,path:path,name:face.name,hash:face.hash)
    }

    /// Only admitted single BMP scalars, directly mapped through the pinned
    /// face. No CTLine fallback, emoji substitution or platform icon assets.
    private func shapeAstronomy(_ text: String,style: TextStyle) throws -> Shape {
        guard let face=astronomy, style.size.isFinite,style.size>0,style.size<=1_000,
              text.utf16.count==1,var code=text.utf16.first,
              [0x25CB,0x25CF,0x25D0,0x25D1].contains(Int(code)) || (0x2648...0x2653).contains(Int(code)),
              let source=CGDataProvider(data:face.data as CFData),let graphics=CGFont(source)
        else { throw FontQualificationError.unadmittedGlyphRun }
        let font=CTFontCreateWithGraphicsFont(graphics,CGFloat(style.size),nil,nil)
        var glyph: CGGlyph=0
        guard CTFontGetGlyphsForCharacters(font,&code,&glyph,1),glyph != 0,
              let path=CTFontCreatePathForGlyph(font,glyph,nil),!path.isEmpty
        else { throw FontQualificationError.missingOutline }
        let advance=CTFontGetAdvancesForGlyphs(font,.horizontal,&glyph,nil,1)
        let bounds=path.boundingBoxOfPath
        let left=max(0,-Double(bounds.minX))
        let metrics=TextMetrics(width:max(advance,Double(bounds.maxX))+left,
                                ascent:max(Double(CTFontGetAscent(font)),Double(bounds.maxY)),
                                descent:max(Double(CTFontGetDescent(font)),-Double(bounds.minY)),leadingOverhang:left)
        guard [metrics.width,metrics.ascent,metrics.descent,metrics.leadingOverhang].allSatisfy({$0.isFinite && $0>=0})
        else { throw FontQualificationError.invalidMetrics }
        return Shape(metrics:metrics,path:path,name:face.name,hash:face.hash)
    }

    public func measure(_ text: String,style: TextStyle) throws -> TextMetrics {
        try shape(text,style:style).metrics
    }

    private func pathData(_ path: CGPath) throws -> String {
        var segments: [String] = []
        var unsupported = false
        func p(_ point: CGPoint) -> String { "\(Double(point.x)) \(Double(point.y))" }
        path.applyWithBlock { pointer in
            let element = pointer.pointee, points = element.points
            switch element.type {
            case .moveToPoint: segments.append("M "+p(points[0]))
            case .addLineToPoint: segments.append("L "+p(points[0]))
            case .addQuadCurveToPoint: segments.append("Q "+p(points[0])+" "+p(points[1]))
            case .addCurveToPoint: segments.append("C "+p(points[0])+" "+p(points[1])+" "+p(points[2]))
            case .closeSubpath: segments.append("Z")
            @unknown default: unsupported = true
            }
        }
        guard !unsupported,!segments.isEmpty else { throw FontQualificationError.missingOutline }
        return segments.joined(separator:" ")
    }

    /// Font-independent static SVG. A label remains semantically available as
    /// an aria-label and data-date; the visible marks are actual glyph outlines.
    /// No font installation or external resource is needed to show the paths.
    public func renderOutlined(_ scene: TemporalScene) throws -> String {
        try SVGExporter.serialize(scene) { value,x,baseline,style,tag in
            let shaped = try shape(value,style:style), b = shaped.path.boundingBoxOfPath
            let ink = [x+Double(b.minX),baseline-Double(b.maxY),Double(b.width),Double(b.height)]
            guard ink.allSatisfy({$0.isFinite}), ink[0] >= -1e-8,ink[1] >= -1e-8,
                  ink[0]+ink[2] <= scene.size.width+1e-8,ink[1]+ink[3] <= scene.size.height+1e-8
            else { throw FontQualificationError.invalidMetrics }
            let box = ink.map{String($0)}.joined(separator:" ")
            return "<path \(tag) aria-label=\"\(SVGExporter.escape(value))\" data-font=\"\(shaped.name)\" data-font-sha256=\"\(shaped.hash)\" data-font-size=\"\(style.size)\" data-ink-box=\"\(box)\" data-origin=\"\(x) \(baseline)\" d=\"\(try pathData(shaped.path))\" transform=\"translate(\(x) \(baseline)) scale(1 -1)\" fill=\"\(SVGExporter.escape(style.color))\"/>"
        }
    }
}
#endif
