/// One granule in a nominal civil day, independent of date and zone.
public struct CivilTime: Hashable, Sendable {
    public enum Precision: String, Hashable, Sendable {
        case hour, minute, second, millisecond, microsecond, nanosecond
    }
    public let hour: Int
    public let minute: Int?
    public let second: Int?
    public let subsecond: Int?
    public let precision: Precision

    private init(_ h: Int, _ m: Int?, _ s: Int?, _ f: Int?, _ p: Precision) throws {
        guard (0...23).contains(h), m.map({ (0...59).contains($0) }) ?? true,
              s.map({ (0...59).contains($0) }) ?? true
        else { throw TemporalValueError.invalidCoordinate }
        let limit: Int
        switch p {
        case .millisecond: limit = 999
        case .microsecond: limit = 999_999
        case .nanosecond: limit = 999_999_999
        default: limit = 0
        }
        guard f.map({ (0...limit).contains($0) }) ?? true else { throw TemporalValueError.invalidCoordinate }
        hour = h; minute = m; second = s; subsecond = f; precision = p
    }
    public init(hour: Int) throws { try self.init(hour,nil,nil,nil,.hour) }
    public init(hour: Int, minute: Int) throws { try self.init(hour,minute,nil,nil,.minute) }
    public init(hour: Int, minute: Int, second: Int) throws { try self.init(hour,minute,second,nil,.second) }
    public init(hour: Int, minute: Int, second: Int, millisecond: Int) throws {
        try self.init(hour,minute,second,millisecond,.millisecond)
    }
    public init(hour: Int, minute: Int, second: Int, microsecond: Int) throws {
        try self.init(hour,minute,second,microsecond,.microsecond)
    }
    public init(hour: Int, minute: Int, second: Int, nanosecond: Int) throws {
        try self.init(hour,minute,second,nanosecond,.nanosecond)
    }

    /// Explicit nominal coverage, not an instant or an elapsed SI duration.
    public var nominalNanosecondCoverage: Range<Int64> {
        let width: Int64
        switch precision {
        case .hour: width = 3_600_000_000_000
        case .minute: width = 60_000_000_000
        case .second: width = 1_000_000_000
        case .millisecond: width = 1_000_000
        case .microsecond: width = 1_000
        case .nanosecond: width = 1
        }
        let seconds = Int64(hour * 3600 + (minute ?? 0) * 60 + (second ?? 0))
        let lower = seconds * 1_000_000_000 + Int64(subsecond ?? 0) * width
        return lower..<(lower + width)
    }
}
