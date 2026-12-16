/// Exact signed integer, unbounded by machine word size (subject to memory).
/// Minimal decimal-magnitude implementation; no implicit floating conversion.
public struct ExactInteger: Hashable, Comparable, Sendable, CustomStringConvertible {
    private let negative: Bool
    private let digits: [UInt8] // little-endian decimal magnitude, canonical

    private init(negative: Bool, digits: [UInt8]) {
        var normalized = digits
        while normalized.count > 1 && normalized.last == 0 { normalized.removeLast() }
        if normalized.isEmpty { normalized = [0] }
        self.digits = normalized
        self.negative = negative && normalized != [0]
    }

    public init(_ value: Int64) {
        self.init(negative: value < 0, digits: String(value.magnitude).utf8.reversed().map { $0 - 48 })
    }
    public init(decimal: String) throws {
        var bytes = Array(decimal.utf8)
        let negative = bytes.first == 45
        if negative { bytes.removeFirst() }
        guard !bytes.isEmpty, bytes.allSatisfy({ (48...57).contains($0) })
        else { throw TemporalValueError.invalidInteger }
        self.init(negative: negative, digits: bytes.reversed().map { $0 - 48 })
    }
    public var description: String {
        (negative ? "-" : "") + digits.reversed().map { String($0) }.joined()
    }
    private static func magnitudeLess(_ a: Self, _ b: Self) -> Bool {
        if a.digits.count != b.digits.count { return a.digits.count < b.digits.count }
        return a.digits.reversed().lexicographicallyPrecedes(b.digits.reversed())
    }
    public static func < (a: Self, b: Self) -> Bool {
        if a.negative != b.negative { return a.negative }
        return a.negative ? magnitudeLess(b,a) : magnitudeLess(a,b)
    }
    public static prefix func - (a: Self) -> Self {
        Self(negative: !a.negative, digits: a.digits)
    }
    public static func + (a: Self, b: Self) -> Self {
        if a.negative == b.negative {
            var result: [UInt8] = [], carry: UInt8 = 0
            for i in 0..<max(a.digits.count,b.digits.count) {
                let sum = (i < a.digits.count ? a.digits[i] : 0) +
                          (i < b.digits.count ? b.digits[i] : 0) + carry
                result.append(sum % 10); carry = sum / 10
            }
            if carry != 0 { result.append(carry) }
            return Self(negative: a.negative, digits: result)
        }
        let (large,small) = magnitudeLess(a,b) ? (b,a) : (a,b)
        var result: [UInt8] = [], borrow = 0
        for i in large.digits.indices {
            var delta = Int(large.digits[i]) - borrow - (i < small.digits.count ? Int(small.digits[i]) : 0)
            borrow = delta < 0 ? 1 : 0
            if borrow != 0 { delta += 10 }
            result.append(UInt8(delta))
        }
        return Self(negative: large.negative, digits: result)
    }
    public static func - (a: Self, b: Self) -> Self { a + (-b) }
}

/// Exact SI nanoseconds; no calendar months, years, or floating seconds.
public struct TemporalDuration: Hashable, Comparable, Sendable {
    public let nanoseconds: ExactInteger
    public init(nanoseconds: ExactInteger) { self.nanoseconds = nanoseconds }
    public static func < (a: Self,b: Self) -> Bool { a.nanoseconds < b.nanoseconds }
    public static func + (a: Self,b: Self) -> Self { Self(nanoseconds: a.nanoseconds + b.nanoseconds) }
    public static func - (a: Self,b: Self) -> Self { Self(nanoseconds: a.nanoseconds - b.nanoseconds) }
}

/// Coordinate from 2000-01-01 12:00:00 TT (J2000).
/// Deliberately no Foundation.Date, Unix, UTC, or wall-clock initializer.
public struct TemporalInstant: Hashable, Comparable, Sendable {
    public let nanoseconds: ExactInteger
    public init(nanoseconds: ExactInteger) { self.nanoseconds = nanoseconds }
    public static func < (a: Self,b: Self) -> Bool { a.nanoseconds < b.nanoseconds }
    public static func + (a: Self,b: TemporalDuration) -> Self { Self(nanoseconds: a.nanoseconds + b.nanoseconds) }
    public static func - (a: Self,b: TemporalDuration) -> Self { Self(nanoseconds: a.nanoseconds - b.nanoseconds) }
    public static func - (a: Self,b: Self) -> TemporalDuration { TemporalDuration(nanoseconds: a.nanoseconds - b.nanoseconds) }
}
