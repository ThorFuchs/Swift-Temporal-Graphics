#if canImport(CoreText)
import Foundation
import CoreText

/// Apple measurement bridge. The caller supplies the concrete installed
/// font matching a resolved design stack; cross-renderer font matching
/// and visual/font-file qualification remain explicit export gates.
public struct CoreTextMeasurer: TextMeasurer {
    public let displayFamily: String
    public let textFamily: String
    public let displayStack: String
    public let textStack: String
    public init(displayFamily: String,textFamily: String,displayStack: String,textStack: String) {
        self.displayFamily = displayFamily; self.textFamily = textFamily
        self.displayStack = displayStack; self.textStack = textStack
    }
    public func measure(_ text: String,style: TextStyle) throws -> TextMetrics {
        let name: String
        if style.fontFamily == textStack { name = textFamily }
        else if style.fontFamily == displayStack { name = displayFamily }
        else { throw GraphicsError.invalidText }
        let font = CTFontCreateWithName(name as CFString,CGFloat(style.size),nil)
        let string = NSAttributedString(string:text,attributes:[NSAttributedString.Key(kCTFontAttributeName as String):font])
        let line = CTLineCreateWithAttributedString(string as CFAttributedString)
        var ascent: CGFloat = 0, descent: CGFloat = 0
        let width = CTLineGetTypographicBounds(line,&ascent,&descent,nil)
        return TextMetrics(width:width,ascent:Double(ascent),descent:Double(descent))
    }
}
extension CoreTextMeasurer: CapHeightMeasuring {
    public func capHeightPerEm(fontFamily: String) throws -> Double {
        let name: String
        if fontFamily == textStack { name = textFamily }
        else if fontFamily == displayStack { name = displayFamily }
        else { throw GraphicsError.invalidText }
        let font = CTFontCreateWithName(name as CFString,1000,nil)
        return Double(CTFontGetCapHeight(font))/1000
    }
}
#endif
