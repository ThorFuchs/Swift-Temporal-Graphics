import TemporalCore
import TemporalFoundation

public enum MonthFacetProfile: String, CaseIterable, Sendable {
    case multiMonth = "calendar.multi-month"
    case quarter = "calendar.quarter"
    case halfYear = "calendar.half-year"
    case year = "calendar.year"
    case fiscalQuarter = "calendar.fiscal-quarter"
    case fiscalHalfYear = "calendar.fiscal-half-year"
    case fiscalYear = "calendar.fiscal-year"
}

/// Half-year is a declared Gregorian grouping, not a new CivilDate granule.
public enum GregorianHalf: Int, Sendable { case first = 1, second = 2 }

public enum MonthFacetPeriod: Sendable {
    case months(CivilDateRange)
    case quarter(CivilDate)
    case halfYear(year: CivilDate, half: GregorianHalf)
    case year(CivilDate)
    case fiscal(FiscalPeriod, naming: FiscalYearNaming)
}

/// Pure month facet projection. The only enumerated anchors are civil days.
/// The facet title has a coarser month identity; unused slots have none.
public struct MonthFacetProjection: Sendable {
    public let profile: MonthFacetProfile
    public let title: String
    public let months: [MonthProjection]
    public let monthLabels: [String]
    public let fiscalIdentity: FiscalSceneIdentity?
    public var days: [CivilDate] {
        months.flatMap { $0.cells.compactMap { cell in
            if case let .day(day) = cell { return day }; return nil
        } }
    }

    public init(period: MonthFacetPeriod, bridge: CalendarBridge,
                mutedWeekdays: Set<Weekday> = []) throws {
        let firstOrdinal: Int, count: Int, profile: MonthFacetProfile, title: String
        func ordinal(_ month: CivilDate) throws -> Int {
            guard case let .month(y,m) = month.granule else { throw GraphicsError.invalidAnchor }
            return y*12+m-1
        }
        var fiscal: FiscalSceneIdentity? = nil
        switch period {
        case let .months(range):
            let a = try ordinal(range.first), b = try ordinal(range.last)
            guard (2...12).contains(b-a+1) else { throw GraphicsError.invalidAnchor }
            firstOrdinal = a; count = b-a+1; profile = .multiMonth
            title = try bridge.monthTitle(range.first) + " – " + bridge.monthTitle(range.last)
        case let .quarter(value):
            guard case let .quarter(y,q) = value.granule else { throw GraphicsError.invalidAnchor }
            firstOrdinal = y*12+(q-1)*3; count = 3; profile = .quarter
            title = "Q\(q) \(y)"
        case let .halfYear(value,half):
            guard case let .year(y) = value.granule else { throw GraphicsError.invalidAnchor }
            firstOrdinal = y*12+(half.rawValue-1)*6; count = 6; profile = .halfYear
            title = "H\(half.rawValue) \(y)"
        case let .year(value):
            guard case let .year(y) = value.granule else { throw GraphicsError.invalidAnchor }
            firstOrdinal = y*12; count = 12; profile = .year; title = String(y)
        case let .fiscal(value,naming):
            let months = try value.months()
            guard let first = months.first else { throw GraphicsError.invalidAnchor }
            firstOrdinal = try ordinal(first); count = months.count
            let identity = FiscalSceneIdentity(period:value,naming:naming)
            fiscal = identity
            let fy = "FY \(value.fiscalYear.labelYear(naming))"
            switch value.kind {
            case .year: profile = .fiscalYear; title = fy
            case .quarter: profile = .fiscalQuarter; title = fy + " / Q\(value.index)"
            case .halfYear: profile = .fiscalHalfYear; title = fy + " / H\(value.index)"
            }
        }
        var projected: [MonthProjection] = [], labels: [String] = []
        let crossYear = firstOrdinal/12 != (firstOrdinal+count-1)/12
        for ordinal in firstOrdinal..<(firstOrdinal+count) {
            let month = try CivilDate(calendarSystem:.gregorianISO,
                                      granule:.month(year:ordinal/12,month:ordinal%12+1))
            projected.append(try MonthProjection(month:month,bridge:bridge,mutedWeekdays:mutedWeekdays))
            labels.append(crossYear || fiscal != nil ? try bridge.monthTitle(month) : try bridge.monthName(month))
        }
        self.profile = profile; self.title = title; self.months = projected; self.monthLabels = labels; self.fiscalIdentity = fiscal
    }
}

/// R2 facet profiles admit exactly these modes, not body text.
public enum MonthFacetMode: Sendable {
    case structure
    case highlight(days: Set<CivilDate>, ranges: [CivilDateRange])
    case annotation([CivilDate:[AnnotationMark]])
}
