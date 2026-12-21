import Foundation

/// Month artwork for an image zone of a month sheet (TG10c, §9).
///
/// The engine stays independent of any illustration library: a host resolves a
/// picture (for example a motif of a Swift-Illustrations edition) and passes its
/// bytes, focal point and editorial title. The pixel size and media type are
/// read from the JPEG or PNG header, never taken on trust. A zone of another
/// ratio shows a cover crop around the focal point; a crop that would discard
/// more than ``maximumLoss`` of the picture is refused, not stretched.
public struct SheetArtwork: Equatable, Sendable {
    public let data: Data
    public let mediaType: SceneImage.MediaType
    public let pixelWidth, pixelHeight: Int
    /// Point of interest, 0…1 from the top left, kept inside every crop.
    public let focalPoint: Point
    /// Editorial title in the sheet's language, e.g. „Immergrüner Winter“.
    public let title: String?
    /// Stable reference of the source, e.g. motif ID, edition and digest.
    public let identity: String?

    /// Largest share of the picture a zone may crop away (draft E1: recomposition limit 45 %).
    public static let maximumLoss = 0.45

    /// Calm area for a title over the picture, from the illustration catalog
    /// (`placement.safeAreas`, role `title`), with the ink proofed against it.
    public let titleSafeArea: SheetSafeArea?

    public init(data: Data,focalPoint: Point = Point(x:0.5,y:0.5),title: String? = nil,identity: String? = nil,
                titleSafeArea: SheetSafeArea? = nil) throws {
        guard let header = Self.header(data), header.width > 0, header.height > 0,
              (0...1).contains(focalPoint.x), (0...1).contains(focalPoint.y)
        else { throw GraphicsError.artworkDoesNotFit }
        self.data = data; mediaType = header.type; pixelWidth = header.width; pixelHeight = header.height
        self.focalPoint = focalPoint; self.title = title; self.identity = identity
        self.titleSafeArea = titleSafeArea
    }

    /// Opt-in title over this picture in a band (draft E1 §6.5/§9): hand it to
    /// `SheetDecoration.Band.titleArea`. Nil without a catalogued safe area.
    public var titleArea: SheetTitleArea? {
        titleSafeArea.map { SheetTitleArea(safeArea:$0,pixelWidth:pixelWidth,pixelHeight:pixelHeight,focalPoint:focalPoint) }
    }

    public var aspectRatio: Double { Double(pixelWidth)/Double(pixelHeight) }

    /// Share of the picture a zone with width : height = `ratio` would crop away.
    public func recompositionLoss(for ratio: Double) -> Double {
        1-min(ratio,aspectRatio)/max(ratio,aspectRatio)
    }

    /// Cover crop in pixels for a zone ratio, centred on the focal point where the edges allow.
    public func crop(for ratio: Double) throws -> Rect {
        guard ratio.isFinite, ratio > 0, recompositionLoss(for:ratio) <= Self.maximumLoss+1e-9
        else { throw GraphicsError.artworkDoesNotFit }
        return Self.cover(width:Double(pixelWidth),height:Double(pixelHeight),focalPoint:focalPoint,ratio:ratio)
    }

    static func cover(width w: Double,height h: Double,focalPoint: Point,ratio: Double) -> Rect {
        let aspect = w/h
        if abs(ratio-aspect) <= 1e-9*aspect { return Rect(x:0,y:0,width:w,height:h) }
        if ratio < aspect {
            let cw = h*ratio
            return Rect(x:min(max(focalPoint.x*w-cw/2,0),w-cw),y:0,width:cw,height:h)
        }
        let ch = w/ratio
        return Rect(x:0,y:min(max(focalPoint.y*h-ch/2,0),h-ch),width:w,height:ch)
    }

    /// Effective resolution of the picture in a zone of `points` width, in pixels per inch (§9.3).
    public func effectiveResolution(zoneWidth points: Double,ratio: Double) throws -> Double {
        guard points > 0 else { throw GraphicsError.artworkDoesNotFit }
        return try crop(for:ratio).width/(points/72)
    }

    func image(for ratio: Double) throws -> SceneImage {
        SceneImage(data:data,mediaType:mediaType,pixelWidth:pixelWidth,pixelHeight:pixelHeight,crop:try crop(for:ratio))
    }

    /// Pixel size and type from a PNG IHDR or the first JPEG SOF segment.
    static func header(_ data: Data) -> (type: SceneImage.MediaType, width: Int, height: Int)? {
        let b = [UInt8](data.prefix(1 << 20))
        func be16(_ i: Int) -> Int { Int(b[i]) << 8 | Int(b[i+1]) }
        func be32(_ i: Int) -> Int { be16(i) << 16 | be16(i+2) }
        if b.count >= 24, b[0..<8] == [0x89,0x50,0x4E,0x47,0x0D,0x0A,0x1A,0x0A], b[12..<16] == [0x49,0x48,0x44,0x52] {
            return (.png,be32(16),be32(20))
        }
        guard b.count >= 4, b[0] == 0xFF, b[1] == 0xD8 else { return nil }
        var i = 2
        while i+9 < b.count {
            guard b[i] == 0xFF else { return nil }
            let marker = b[i+1]
            if marker == 0xFF { i += 1; continue }
            if marker == 0xD8 || marker == 0x01 || (0xD0...0xD7).contains(marker) { i += 2; continue }
            let length = be16(i+2)
            guard length >= 2 else { return nil }
            if (0xC0...0xCF).contains(marker), ![0xC4,0xC8,0xCC].contains(marker) {
                return (.jpeg,be16(i+7),be16(i+5))
            }
            i += 2+length
        }
        return nil
    }
}

/// A rectangle of a picture in 0…1 coordinates (top left origin) with the ink
/// proofed against it, e.g. „#282D25“ on a light calm area.
public struct SheetSafeArea: Equatable, Sendable {
    public let rect: Rect
    public let ink: String
    public init(rect: Rect,ink: String) throws {
        guard rect.x >= 0, rect.y >= 0, rect.width > 0, rect.height > 0,
              rect.x+rect.width <= 1+1e-9, rect.y+rect.height <= 1+1e-9,
              SheetColor(hex:ink) != nil
        else { throw GraphicsError.invalidText }
        self.rect = rect; self.ink = ink
    }
}

/// Where a title may stand over band artwork, independent of the picture bytes:
/// the solver maps the safe area through the cover crop of the band's ratio.
public struct SheetTitleArea: Equatable, Sendable {
    public let safeArea: SheetSafeArea
    public let pixelWidth, pixelHeight: Int
    public let focalPoint: Point

    /// The safe area in 0…1 coordinates of a zone of `ratio`, or nil when the
    /// crop cuts more than a tenth of it away.
    func zoneRect(ratio: Double) -> Rect? {
        let w = Double(pixelWidth), h = Double(pixelHeight)
        let crop = SheetArtwork.cover(width:w,height:h,focalPoint:focalPoint,ratio:ratio)
        let a = safeArea.rect
        let x0 = max(a.x*w,crop.x), x1 = min((a.x+a.width)*w,crop.x+crop.width)
        let y0 = max(a.y*h,crop.y), y1 = min((a.y+a.height)*h,crop.y+crop.height)
        guard x1 > x0, y1 > y0, (x1-x0)*(y1-y0) >= 0.9*a.width*w*a.height*h else { return nil }
        return Rect(x:(x0-crop.x)/crop.width,y:(y0-crop.y)/crop.height,width:(x1-x0)/crop.width,height:(y1-y0)/crop.height)
    }
}

/// A finding of the image admission rules (draft E1 §9.3) for supplied artwork.
public enum SheetArtworkWarning: Equatable, Sendable {
    /// Print: fewer than 200 pixels per inch in the zone (the picture would be enlarged).
    case lowPrintResolution(zone: MonthSheetGeometry.ImageZone.Kind,pixelsPerInch: Double)
    /// Screen: fewer picture pixels than device pixels in the zone.
    case upscaledOnScreen(zone: MonthSheetGeometry.ImageZone.Kind,pixelsPerPoint: Double,scale: Double)
    /// The crop discards 15 % to 45 % of the picture: admitted only with a set focal point.
    case recomposed(zone: MonthSheetGeometry.ImageZone.Kind,loss: Double)
}

extension MonthSheetLayout {
    /// Lowest admitted print resolution (§9.3).
    public static let minimumPrintResolution = 200.0

    /// Check supplied artwork against the zones of this layout (§9.3): print
    /// resolution, screen upscaling at `screenScale` device pixels per point,
    /// and crops beyond 15 %. Crops beyond 45 % are already refused.
    public func qualify(artwork: [MonthSheetGeometry.ImageZone.Kind: SheetArtwork],medium: SheetMedium,
                        screenScale: Double = 2) throws -> [SheetArtworkWarning] {
        var warnings: [SheetArtworkWarning] = []
        for zone in [geometry.band,geometry.side].compactMap({ $0 }) {
            guard let art = artwork[zone.kind] else { continue }
            let crop = try art.crop(for:zone.ratio)
            switch medium {
            case .print:
                let ppi = crop.width/(zone.rect.width/72)
                if ppi < Self.minimumPrintResolution { warnings.append(.lowPrintResolution(zone:zone.kind,pixelsPerInch:ppi)) }
            case .screen:
                let ppp = crop.width/zone.rect.width
                if ppp < screenScale { warnings.append(.upscaledOnScreen(zone:zone.kind,pixelsPerPoint:ppp,scale:screenScale)) }
            }
            let loss = art.recompositionLoss(for:zone.ratio)
            if loss >= 0.15 { warnings.append(.recomposed(zone:zone.kind,loss:loss)) }
        }
        return warnings
    }
}
