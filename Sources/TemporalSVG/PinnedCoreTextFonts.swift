#if canImport(CoreText) && canImport(CryptoKit)
import Foundation
import CoreGraphics
import CoreText
import ImageIO
import CryptoKit
import Fonts
import TemporalGraphics

public enum FontQualificationError: Error, Equatable, Sendable {
    case missingResource, invalidLock, hashMismatch, unsupportedStack, invalidFont
    case unadmittedGlyphRun, missingOutline, invalidMetrics
    /// The files of a catalogue face are in a pack that the app does not link.
    case packNotLinked(String)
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
    /// One CGFont per verified face, created once. Re-creating it per call
    /// gives every CTFont a new identity, and the attribute-dictionary cache
    /// of NSAttributedString then grows without bound (4 GB in TG06 specimens).
    private final class GraphicsFont: @unchecked Sendable {
        let font: CGFont
        init(_ font: CGFont) { self.font = font }
    }
    private struct Face: Sendable {
        let name: String
        let data: Data
        let hash: String
        let graphics: GraphicsFont
        var isVariable = false
        /// A variable face keeps its optical size at every size of the text. Core Text would otherwise
        /// move it along with the size, and the run would no longer be the instance that was loaded.
        func font(size: Double) -> CTFont {
            let fixed = isVariable
                ? CTFontDescriptorCreateWithAttributes([kCTFontOpticalSizeAttribute:"none"] as CFDictionary) : nil
            return CTFontCreateWithGraphicsFont(graphics.font,CGFloat(size),nil,fixed)
        }
    }
    private struct Shape {
        let metrics: TextMetrics
        let path: CGPath
        let name,hash: String
    }
    private let sans,serif: Face
    private let astronomy: Face?
    /// Faces from the shared Swift-Fonts catalogue, keyed by face ID
    /// (`source-sans-3/semibold`). Byte-verified against the catalogue on load.
    /// `@600` after the ID of a variable face is a weight on its `wght` axis
    /// (`inter/regular@600`); its other axes stay at their default.
    private var catalog: [String: Face] = [:]
    private struct AstroLock: Decodable {
        let schemaVersion,bytes: Int
        let file,postScriptName,sha256: String
        let scalars: [String]
    }

    /// `catalogFaces`: face IDs of runtime faces in the Swift-Fonts
    /// catalogue to admit next to the pinned Noto faces (TG10 sheets).
    public static func bundled(includeAstronomySymbols: Bool = false,catalogFaces: Set<String> = []) throws -> Self {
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
            return Face(name:name,data:data,hash:hash,graphics:GraphicsFont(font))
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
            astro = Face(name:item.postScriptName,data:data,hash:hash,graphics:GraphicsFont(font))
        }
        var result = try Self(sans:load("sans","NotoSans-Regular"),serif:load("serif","NotoSerif-Regular"),astronomy:astro)
        if !catalogFaces.isEmpty {
            let fonts = try FontCatalog.bundled()
            for id in catalogFaces.sorted() {
                let parts = id.split(separator:"@",omittingEmptySubsequences:false)
                guard let family = id.split(separator:"/").first, parts.count <= 2
                else { throw FontQualificationError.unsupportedStack }
                let found = fonts.lookup(.familyID(FontFamilyID(String(family))))
                if case let .packNotLinked(missing,_) = found { throw FontQualificationError.packNotLinked(missing.pack ?? String(family)) }
                guard case let .runtime(runtime,_) = found,
                      let face = runtime.face(FontFaceID(String(parts[0]))),face.faceIndex == 0
                else { throw FontQualificationError.unsupportedStack }
                var weight: Double?
                if parts.count == 2 {
                    guard let value = Double(parts[1]),let axis = face.variationAxes.first(where:{ $0.tag == "wght" }),
                          (axis.minimum...axis.maximum).contains(value) else { throw FontQualificationError.unsupportedStack }
                    weight = value
                }
                let data = try fonts.verify(face)
                guard let source = CGDataProvider(data:data as CFData),var font = CGFont(source),
                      let name = font.postScriptName,name as String == face.postScriptName
                else { throw FontQualificationError.invalidFont }
                if let weight {
                    // The names of the axes are those of the file, so the weight is found by its range.
                    let wanted = face.variationAxes.first { $0.tag == "wght" }!
                    guard let axis = (font.variationAxes as? [[String:Any]])?.first(where:{
                              ($0[CGFont.variationAxisMinValue as String] as? NSNumber)?.doubleValue == wanted.minimum
                                  && ($0[CGFont.variationAxisMaxValue as String] as? NSNumber)?.doubleValue == wanted.maximum }),
                          let key = axis[CGFont.variationAxisName as String] as? String,
                          let varied = font.copy(withVariations:[key:weight] as CFDictionary)
                    else { throw FontQualificationError.invalidFont }
                    font = varied
                }
                // An instance has its own name; every run has to keep it.
                let graphics = GraphicsFont(font),isVariable = !face.variationAxes.isEmpty
                let loaded = Face(name:"",data:data,hash:face.sha256,graphics:graphics,isVariable:isVariable)
                result.catalog[id] = Face(name:CTFontCopyPostScriptName(loaded.font(size:16)) as String,
                                          data:data,hash:face.sha256,graphics:graphics,isVariable:isVariable)
            }
        }
        return result
    }

    private func shape(_ text: String,style: TextStyle) throws -> Shape {
        if style.fontFamily == "Temporal Astro Symbols" {
            return try shapeAstronomy(text,style:style)
        }
        let face: Face
        switch style.fontFamily {
        case "Noto Sans, Arial, sans-serif": face = sans
        case "Noto Serif, Georgia, serif": face = serif
        default:
            guard let admitted = catalog[style.fontFamily] else { throw FontQualificationError.unsupportedStack }
            face = admitted
        }
        guard style.size.isFinite, style.size > 0, style.size <= 1_000,
              !text.isEmpty,text.utf8.count <= 4_096,
              !text.unicodeScalars.contains(where:{$0.value < 32 || (0x7f...0x9f).contains($0.value)})
        else { throw FontQualificationError.invalidMetrics }
        let font = face.font(size:style.size)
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
            // TrueType (glyf/loca) or CFF outlines; cmap, hmtx and head always.
            var outlines = false
            for tag in [0x676c7966,0x6c6f6361,0x43464620,0x43464632,0x636d6170,0x686d7478,0x68656164] as [CTFontTableTag] {
                let a = CTFontCopyTable(actual,tag,[]), b = CTFontCopyTable(font,tag,[])
                let required = [0x636d6170,0x686d7478,0x68656164].contains(tag)
                if a == nil, b == nil, !required { continue }
                guard let a, let b, CFEqual(a,b) else { throw FontQualificationError.unadmittedGlyphRun }
                if [0x676c7966,0x43464620,0x43464632].contains(tag) { outlines = true }
            }
            guard outlines else { throw FontQualificationError.unadmittedGlyphRun }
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
              [0x25CB,0x25CF,0x25D0,0x25D1].contains(Int(code)) || (0x2648...0x2653).contains(Int(code))
        else { throw FontQualificationError.unadmittedGlyphRun }
        let font=CTFontCreateWithGraphicsFont(face.graphics.font,CGFloat(style.size),nil,nil)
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
        try autoreleasepool { try shape(text,style:style).metrics }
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

    /// One vector PDF page of the scene, drawn exactly like ``renderOutlined(_:)``: the same
    /// rectangles, circles and polygons, and every label as the outline of the pinned face.
    /// The page is the scene size in points; nothing depends on installed fonts.
    public func renderPDF(_ scene: TemporalScene) throws -> Data {
        let width = scene.size.width, height = scene.size.height
        guard width.isFinite, height.isFinite, width > 0, height > 0 else { throw FontQualificationError.invalidMetrics }
        let data = NSMutableData()
        var box = CGRect(x:0,y:0,width:width,height:height)
        guard let consumer = CGDataConsumer(data:data as CFMutableData),
              let context = CGContext(consumer:consumer,mediaBox:&box,[kCGPDFContextTitle:scene.title] as CFDictionary)
        else { throw FontQualificationError.invalidMetrics }
        context.beginPDFPage(nil)
        // Scene coordinates run downward from the top-left corner, like SVG.
        context.translateBy(x:0,y:height)
        context.scaleBy(x:1,y:-1)
        func color(_ value: String) throws -> CGColor {
            let hex = value.hasPrefix("#") ? value.dropFirst() : Substring(value)
            guard hex.count == 6, let rgb = UInt32(hex,radix:16) else { throw FontQualificationError.invalidMetrics }
            return CGColor(srgbRed:CGFloat((rgb >> 16) & 0xff)/255,green:CGFloat((rgb >> 8) & 0xff)/255,
                           blue:CGFloat(rgb & 0xff)/255,alpha:1)
        }
        /// Fills the current path of `element` with its gradient or pattern, else with `color`.
        func paint(_ element: SceneElement,_ plain: String) throws {
            guard let fill = element.fill, let area = element.fillBox else {
                context.setFillColor(try color(plain)); context.fillPath(); return
            }
            context.saveGState()
            context.clip()
            switch fill {
            case let .gradient(angle,stops):
                guard let space = CGColorSpace(name:CGColorSpace.sRGB),
                      let gradient = CGGradient(colorsSpace:space,colors:try stops.map { try color($0.color) } as CFArray,locations:stops.map { CGFloat($0.offset) })
                else { throw FontQualificationError.invalidMetrics }
                let (a,b) = SceneFill.ends(angle:angle,in:area)
                context.drawLinearGradient(gradient,start:CGPoint(x:a.x,y:a.y),end:CGPoint(x:b.x,y:b.y),
                                           options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
            case let .tile(tile):
                context.setFillColor(try color(tile.background))
                context.fill(CGRect(x:area.x-1,y:area.y-1,width:area.width+2,height:area.height+2))
                let columns = Int((area.x/tile.width).rounded(.down))...Int(((area.x+area.width)/tile.width).rounded(.down))
                let rows = Int((area.y/tile.height).rounded(.down))...Int(((area.y+area.height)/tile.height).rounded(.down))
                // One path for all copies of a shape, so that neighbours meet without a seam.
                for shape in tile.shapes {
                    context.beginPath()
                    for row in rows {
                        for column in columns {
                            let dx = Double(column)*tile.width, dy = Double(row)*tile.height
                            switch shape.outline {
                            case let .rectangle(x,y,width,height): context.addRect(CGRect(x:x+dx,y:y+dy,width:width,height:height))
                            case let .ellipse(x,y,rx,ry): context.addEllipse(in:CGRect(x:x+dx-rx,y:y+dy-ry,width:2*rx,height:2*ry))
                            case let .polygon(v):
                                context.addLines(between:stride(from:0,to:v.count-1,by:2).map { CGPoint(x:v[$0]+dx,y:v[$0+1]+dy) })
                                context.closePath()
                            }
                        }
                    }
                    context.setFillColor(try color(shape.color))
                    context.fillPath(using:.evenOdd)
                }
            }
            context.restoreGState()
        }
        for element in scene.elements {
            switch element.primitive {
            case let .rect(r,fill,stroke,lineWidth,radius):
                let rect = CGRect(x:r.x,y:r.y,width:r.width,height:r.height)
                let corner = min(CGFloat(radius),rect.width/2,rect.height/2)
                let path = corner > 0 ? CGPath(roundedRect:rect,cornerWidth:corner,cornerHeight:corner,transform:nil)
                                      : CGPath(rect:rect,transform:nil)
                if let fill {
                    context.addPath(path); try paint(element,fill)
                }
                if let stroke {
                    context.addPath(path); context.setStrokeColor(try color(stroke))
                    context.setLineWidth(CGFloat(lineWidth)); context.strokePath()
                }
            case let .text(value,x,baseline,style):
                let shaped = try shape(value,style:style)
                var transform = CGAffineTransform(translationX:x,y:baseline).scaledBy(x:1,y:-1)
                guard let path = shaped.path.copy(using:&transform) else { throw FontQualificationError.missingOutline }
                context.addPath(path); context.setFillColor(try color(style.color)); context.fillPath()
            case let .circle(x,y,radius,fill):
                context.addEllipse(in:CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius))
                try paint(element,fill)
            case let .polygon(points,fill):
                guard let first = points.first else { continue }
                context.move(to:CGPoint(x:first.x,y:first.y))
                for point in points.dropFirst() { context.addLine(to:CGPoint(x:point.x,y:point.y)) }
                context.closePath()
                try paint(element,fill)
            case let .image(r,image):
                let c = image.crop
                guard let source = CGImageSourceCreateWithData(image.data as CFData,nil),
                      let full = CGImageSourceCreateImageAtIndex(source,0,nil),
                      full.width == image.pixelWidth, full.height == image.pixelHeight,
                      let cropped = full.cropping(to:CGRect(x:c.x,y:c.y,width:c.width,height:c.height))
                else { throw FontQualificationError.invalidMetrics }
                // The page is flipped to run downward; images draw upward, so flip locally.
                context.saveGState()
                context.translateBy(x:r.x,y:r.y+r.height)
                context.scaleBy(x:1,y:-1)
                context.interpolationQuality = .high
                context.draw(cropped,in:CGRect(x:0,y:0,width:r.width,height:r.height))
                context.restoreGState()
            }
        }
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

    /// Font-independent static SVG. A label remains semantically available as
    /// an aria-label and data-date; the visible marks are actual glyph outlines.
    /// No font installation or external resource is needed to show the paths.
    /// `idPrefix` starts the ids of gradients and patterns.
    public func renderOutlined(_ scene: TemporalScene,idPrefix: String = "") throws -> String {
        try SVGExporter.serialize(scene,idPrefix:idPrefix) { value,x,baseline,style,tag in
            let shaped = try shape(value,style:style), b = shaped.path.boundingBoxOfPath
            let ink = [x+Double(b.minX),baseline-Double(b.maxY),Double(b.width),Double(b.height)]
            guard ink.allSatisfy({$0.isFinite}), ink[0] >= -1e-8,ink[1] >= -1e-8,
                  ink[0]+ink[2] <= scene.size.width+1e-8,ink[1]+ink[3] <= scene.size.height+1e-8
            else { throw FontQualificationError.invalidMetrics }
            let box = ink.map{String($0)}.joined(separator:" ")
            // An element's own accessible name (e.g. the full weekday behind an
            // initial) wins; otherwise the visible text is the label.
            let aria = tag.contains(" aria-label=") ? " data-text=\"\(SVGExporter.escape(value))\""
                                                     : " aria-label=\"\(SVGExporter.escape(value))\""
            return "<path \(tag)\(aria) data-font=\"\(shaped.name)\" data-font-sha256=\"\(shaped.hash)\" data-font-size=\"\(style.size)\" data-ink-box=\"\(box)\" data-origin=\"\(x) \(baseline)\" d=\"\(try pathData(shaped.path))\" transform=\"translate(\(x) \(baseline)) scale(1 -1)\" fill=\"\(SVGExporter.escape(style.color))\"/>"
        }
    }
}

/// TG10 sizes every role by cap height; read from the pinned faces' OS/2 table.
extension PinnedCoreTextFonts: CapHeightMeasuring {
    public func capHeightPerEm(fontFamily: String) throws -> Double {
        let face: Face
        switch fontFamily {
        case "Noto Sans, Arial, sans-serif": face = sans
        case "Noto Serif, Georgia, serif": face = serif
        default:
            guard let admitted = catalog[fontFamily] else { throw FontQualificationError.unsupportedStack }
            face = admitted
        }
        let font = face.font(size:1000)
        let value = Double(CTFontGetCapHeight(font))/1000
        guard value.isFinite, value > 0 else { throw FontQualificationError.invalidMetrics }
        return value
    }
}
#endif
