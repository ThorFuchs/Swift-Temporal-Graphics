import TemporalCore

extension CalendarBridge {
    /// Explicit inclusive civil-day projection, never an elapsed duration.
    public func coverage(of period: FiscalPeriod) throws -> CivilDayCoverage {
        let months = try period.months()
        let parts = try months.map { try coverage(of:$0) }
        guard let first = parts.first, let last = parts.last else {
            throw CalendarBridgeError.unsupportedDate
        }
        return CivilDayCoverage(first:first.first,last:last.last,
                                dayCount:parts.reduce(0) { $0+$1.dayCount })
    }
}
