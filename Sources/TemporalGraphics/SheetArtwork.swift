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

    public init(data: Data,focalPoint: Point = Point(x:0.5,y:0.5),title: String? = nil,identity: String? = nil) throws {
        guard let header = Self.header(data), header.width > 0, header.height > 0,
              (0...1).contains(focalPoint.x), (0...1).contains(focalPoint.y)
        else { throw GraphicsError.artworkDoesNotFit }
        self.data = data; mediaType = header.type; pixelWidth = header.width; pixelHeight = header.height
        self.focalPoint = focalPoint; self.title = title; self.identity = identity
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
        let w = Double(pixelWidth), h = Double(pixelHeight)
        if abs(ratio-aspectRatio) <= 1e-9*aspectRatio { return Rect(x:0,y:0,width:w,height:h) }
        if ratio < aspectRatio {
            let cw = h*ratio
            return Rect(x:min(max(focalPoint.x*w-cw/2,0),w-cw),y:0,width:cw,height:h)
        }
        let ch = w/ratio
        return Rect(x:0,y:min(max(focalPoint.y*h-ch/2,0),h-ch),width:w,height:ch)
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
