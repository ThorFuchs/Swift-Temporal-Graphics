// SPDX-License-Identifier: Apache-2.0
import DiagramKit
import Foundation
import TemporalCalendarPresets
import TemporalCore
import TemporalDesign
import TemporalFoundation
import TemporalGraphics
import TemporalSVG
#if canImport(CoreText) && canImport(CryptoKit)
import Synchronization
#endif

extension DiagramLanguage {
    /// Native calendars of Swift-Temporal-Graphics: one `*.temporal.json` document per calendar.
    public static let temporal = DiagramLanguage(id: "temporal")!
}

/// The native calendar profiles of TG04–TG08 as a Swift-DiagramKit engine, so that
/// Swift-Diagram-Engine draws month, multi-month, quarter, half-year, year, fiscal, day and week
/// calendars next to Mermaid, Vega-Lite and the other engines.
///
/// ```swift
/// let registry = try DiagramRegistry(TemporalDiagramEngine.registrations)
/// let source = #"{"profile": "calendar.month-grid", "period": "2026-12"}"#
/// let artwork = try await registry.render(DiagramRequest(language: .temporal, source: source))
/// ```
///
/// - Language `temporal`: fence `temporal`, files `*.temporal.json`. The source is a
///   ``TemporalDiagramSpec`` document.
/// - The size comes from the document's `size`, else from `DiagramRequest/chartSize`, else from
///   the profile's reviewed specimen size (``defaultSize(for:)``).
/// - Without a `theme`, light requests draw `editorial` and dark requests `midnight`.
/// - The themes `rounded` and `rounded-midnight` draw with Inter. The app links `FontPackSans` of Swift-Fonts for them.
/// - TG10 sheets (`calendar.sheet-month`, `calendar.sheet-year`) draw with Source Sans 3 from the
///   Swift-Fonts catalogue and need a measurer with cap heights (`SheetTextMeasurer`).
/// - Everything is drawn natively, off the main actor, with the pinned Noto faces of the TG05 font
///   lock: no WebKit, JavaScript, network or installed fonts. Text becomes glyph outlines in both
///   the SVG and the PDF, so the artwork looks the same everywhere.
/// - `DiagramRequest/style` applies where the document sets no `theme`: its background, ink, line
///   colour, accent and the first three palette colours. The other fills are mixed from them. Entries, chips and
///   ranges take the gradient or pattern of their palette colour, in soft shades because words stand on them. Its font
///   applies when Swift-Fonts has the family and the app links its pack; otherwise the calendar keeps
///   the faces of its theme. The text size stays with the calendar, whose cells are laid out for it.
/// - The request's `idPrefix` starts the IDs of gradients and patterns. The SVG has no others.
/// - Drawing needs CoreText (Apple platforms). Elsewhere ``render(_:)`` reports
///   `DiagramError/engine(_:)`, while ``scene(for:measurer:)`` still lays calendars out with any
///   ``TextMeasurer``.
@MainActor
public final class TemporalDiagramEngine: DiagramEngine {
    /// The version of the engine's output. It changes whenever the artwork for an equal request
    /// can change, so it belongs in every persistent cache key.
    public nonisolated static let engineVersion = "temporal-graphics-0.6.1"
    /// The package that provides the engine.
    public nonisolated static let packageName = "Swift-Temporal-Graphics"
    /// The longest source the engine accepts, in UTF-8 bytes.
    public nonisolated static let maximumSourceLength = 65_536

    /// The descriptor of the calendar engine.
    public nonisolated static let descriptor = DiagramEngineDescriptor(
        language: .temporal, displayName: "Temporal", engineVersion: engineVersion, upstreamVersion: "catalogue-r2",
        package: packageName, fenceNames: ["temporal"], fileExtensions: ["temporal.json"], sourceFormat: .json,
        maximumSourceLength: maximumSourceLength, supportsDarkAppearance: true)

    /// The registration of the calendar engine.
    public nonisolated static var registrations: [DiagramRegistry.Registration] {
        [DiagramRegistry.Registration(descriptor: descriptor) { TemporalDiagramEngine() }]
    }

    /// Results that depend on the request alone: artwork and rejected sources.
    private var cache: [DiagramRequest: Result<DiagramArtwork, DiagramError>] = [:]
    private var cacheOrder: [DiagramRequest] = []
    /// The most results ``cached(_:)`` keeps.
    public var cacheLimit = 64

    /// Creates an engine with an empty cache.
    public init() {}

    /// Draws the request off the main actor.
    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        guard request.language == .temporal else { throw DiagramError.unsupportedLanguage(request.language) }
        if let cached = cache[request] { return try cached.get() }
        let result = await Task.detached(priority: Task.currentPriority) {
            Self.artwork(for: request)
        }.value
        try Task.checkCancellation()
        if case .failure(let error) = result, error.isTransient { throw error }
        store(result, for: request)
        return try result.get()
    }

    /// The result of an earlier render of an equal request.
    public func cached(_ request: DiagramRequest) -> Result<DiagramArtwork, DiagramError>? {
        cache[request]
    }

    /// Loads the tokens and the pinned fonts.
    public func prewarm() async {
        _ = await Task.detached { (Self.tokens, Self.fonts) }.value
    }

    /// Empties the cache.
    public func reset() {
        cache.removeAll()
        cacheOrder.removeAll()
    }

    private func store(_ result: Result<DiagramArtwork, DiagramError>, for request: DiagramRequest) {
        guard cacheLimit > 0 else { return }
        if cache.updateValue(result, forKey: request) == nil { cacheOrder.append(request) }
        while cacheOrder.count > cacheLimit { cache[cacheOrder.removeFirst()] = nil }
    }

    // MARK: Layout

    /// The A0 design tokens, loaded once.
    nonisolated static let tokens: Result<DesignTokens, DiagramError> = {
        do { return .success(try DesignTokens.atlas()) } catch { return .failure(.engine("loading the A0 tokens: \(error)")) }
    }()

    /// The size a profile draws at when neither the document nor the request sets one: the
    /// reviewed specimen sizes of TG05–TG08, with the height of month profiles following the
    /// number of week rows.
    public nonisolated static func defaultSize(for spec: TemporalDiagramSpec, rows: Int = 5) -> Size {
        switch spec.profile {
        case .monthGrid: Size(width: 800, height: rows == 6 ? 560 : 480)
        case .monthFolio: Size(width: 800, height: 180 + Double(rows) * 82)
        case .multiMonth, .quarter, .halfYear, .year:
            Size(width: 900, height: [1: 410, 2: 680, 3: 940][rows] ?? 1200)
        case .dayCard: Size(width: 480, height: 440)
        case .dayFolio: Size(width: 960, height: 420)
        case .weekStrip: spec.orientation == .vertical ? Size(width: 650, height: 1350) : Size(width: 1100, height: 420)
        case .weekGrid: Size(width: 1240, height: 470)
        case .sheetMonth:
            switch (spec.sheet?.monthPreset.id, spec.sheet?.medium) {
            case ("wall-print", _): Size(width: 595.28, height: 841.89)
            case ("month-generous", _): Size(width: 720, height: 480)
            default: Size(width: 420, height: spec.sheet?.monthPreset.decoration.isEmpty == false ? 560 : 440)
            }
        case .sheetDay, .sheetWeek: dayWeekSize(spec)
        case .sheetYear:
            if spec.sheet?.layout == .scroll { Size(width: 375, height: 0) }
            else if case .print = spec.sheet?.medium { Size(width: 841.89, height: 1190.55) }
            else { Size(width: 900, height: 1200) }
        default:
            if case let .figure(figure) = spec.period { CivilFigureRenderer.defaultSize(for: figure) } else { Size(width: 900, height: 600) }
        }
    }

    /// Default sizes of the TG11 sheets: a 360 pt card, a 2:1 folio, a wide strip, a
    /// desktop week grid or an A5 landscape planner in print.
    nonisolated static func dayWeekSize(_ spec: TemporalDiagramSpec) -> Size {
        let preset = spec.sheet?.dayWeekPreset ?? .dayCard
        let band = preset.decoration.band.map { 1 + 1 / $0.ratio } ?? 1
        var print = false
        if case .print = spec.sheet?.medium { print = true }
        switch preset.view {
        case .dayCard: return Size(width: 360, height: (360 * band).rounded())
        case .dayFolio: return preset.arrangement == .stacked ? Size(width: 375, height: 600) : Size(width: 720, height: 360)
        case .weekStrip: return preset.arrangement == .vertical ? Size(width: 375, height: 720) : Size(width: 720, height: (220 * band).rounded())
        case .weekGrid: return print ? Size(width: 595.28, height: 419.53) : Size(width: 1200, height: (560 * band).rounded())
        }
    }

    /// Parses, projects and lays out a request with `measurer`, synchronously on the calling
    /// thread. Available on every platform. `finish` applies to every profile except the
    /// `calendar.sheet-*` ones. In the refined finish, the default, a calendar without a requested size is as high as its content.
    public nonisolated static func scene(for request: DiagramRequest, measurer: any TextMeasurer, finish: CalendarFinish = .refined)
        throws(DiagramError) -> TemporalScene {
        guard request.language == .temporal else { throw .unsupportedLanguage(request.language) }
        if let prefix = request.idPrefix, !isValidIDPrefix(prefix) {
            throw .invalidOptions("idPrefix must be 1 to 64 ASCII letters, digits, - or _, starting with a letter")
        }
        if let size = request.chartSize {
            guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0,
                  size.width <= 16_384, size.height <= 16_384 else {
                throw .invalidOptions("chartSize must be greater than 0 and at most 16384 points")
            }
        }
        guard request.source.utf8.count <= maximumSourceLength else { throw .tooLong(limit: maximumSourceLength) }
        let spec: TemporalDiagramSpec
        do {
            spec = try TemporalDiagramSpec(json: request.source)
        } catch {
            throw .parse(DiagramDiagnostic(message: error.description))
        }
        let theme = spec.theme(for: request.appearance)
        let tokens = try styledTokens(for: request, spec: spec)
        let requested = spec.size ?? request.chartSize.map { Size(width: $0.width, height: $0.height) }
        let scene = try scene(spec, tokens: tokens, theme: theme, requested: requested, measurer: measurer, finish: finish)
        guard spec.theme == nil, let style = request.style, let colors = try? tokens.theme(theme) else { return scene }
        return scene.filled(fills(of: style, theme: colors), theme: colors)
    }

    private nonisolated static func scene(_ spec: TemporalDiagramSpec, tokens: DesignTokens, theme: ThemeName, requested: Size?,
                                          measurer: any TextMeasurer, finish: CalendarFinish) throws(DiagramError) -> TemporalScene {
        do {
            if let sheet = spec.sheet {
                return try sheetScene(spec, sheet, tokens: tokens, theme: theme, requested: requested, measurer: measurer)
            }
            let refined = RefinedCalendarRenderer(tokens: tokens, measurer: measurer)
            switch spec.period {
            case .figure(let figure) where finish == .refined:
                return try refined.figure(figure, title: spec.title, presentation: spec.presentation, mutedWeekdays: spec.mutedWeekdays,
                                          theme: theme, size: requested)
            case .figure(let figure):
                return try CivilFigureRenderer(tokens: tokens, measurer: measurer).scene(
                    figure, title: spec.title, presentation: spec.presentation, mutedWeekdays: spec.mutedWeekdays, theme: theme,
                    size: requested)
            case .year:
                throw TemporalSpecError("a year period belongs to calendar.sheet-year", at: "/period")
            case .month(let month):
                let projection = try MonthProjection(month: month, bridge: spec.presentation.bridge,
                                                     mutedWeekdays: spec.mutedWeekdays)
                let mode: MonthContentMode = switch spec.content {
                case .structure: .structure
                case let .highlight(days, ranges): .highlight(days: days, ranges: ranges)
                case let .annotation(marks): .annotation(marks)
                case let .content(lines): .content(lines.mapValues { $0.joined(separator: "\n") })
                }
                if finish == .refined, spec.profile != .monthFolio {
                    return try refined.month(projection, mode: mode, theme: theme, size: requested)
                }
                return try MonthRenderer(tokens: tokens, measurer: measurer).scene(
                    projection: projection, profile: spec.profile == .monthFolio ? .folio : .grid, mode: mode, theme: theme,
                    size: requested ?? defaultSize(for: spec, rows: projection.rows), finish: finish)
            case .facet(let period):
                let projection = try MonthFacetProjection(period: period, bridge: spec.presentation.bridge,
                                                          mutedWeekdays: spec.mutedWeekdays)
                guard projection.profile.rawValue == spec.profile.rawValue else {
                    throw TemporalSpecError("the period draws \(projection.profile.rawValue), not \(spec.profile.rawValue)",
                                            at: "/period")
                }
                let mode: MonthFacetMode
                switch spec.content {
                case .structure: mode = .structure
                case let .highlight(days, ranges): mode = .highlight(days: days, ranges: ranges)
                case let .annotation(marks): mode = .annotation(marks)
                case .content: throw TemporalSpecError("facet profiles carry no content", at: "/content")
                }
                if finish == .refined { return try refined.facets(projection, mode: mode, theme: theme, size: requested) }
                let count = projection.months.count, rows = (count + min(3, count) - 1) / min(3, count)
                return try MonthFacetRenderer(tokens: tokens, measurer: measurer).scene(
                    projection: projection, mode: mode, theme: theme, size: requested ?? defaultSize(for: spec, rows: rows))
            case .dayWeek(let context):
                let projection = try DayWeekProjection(context: context, presentation: spec.presentation,
                                                       mutedWeekdays: spec.mutedWeekdays)
                let mode: DayWeekMode = switch spec.content {
                case .structure: .structure
                case let .highlight(days, ranges): .highlight(days: days, ranges: ranges)
                case let .annotation(marks): .annotation(marks)
                case let .content(lines): .content(lines)
                }
                guard let profile = DayWeekProfile(rawValue: spec.profile.rawValue) else {
                    throw TemporalSpecError("the period does not fit \(spec.profile.rawValue)", at: "/period")
                }
                if finish == .refined {
                    return try refined.days(projection, profile: profile, mode: mode, presentation: spec.presentation, theme: theme, size: requested,
                                            orientation: spec.orientation)
                }
                return try DayWeekRenderer(tokens: tokens, measurer: measurer).scene(
                    projection: projection, profile: profile, mode: mode, theme: theme,
                    size: requested ?? defaultSize(for: spec), orientation: spec.orientation)
            }
        } catch let error as DiagramError {
            throw error
        } catch let error as TemporalSpecError {
            throw .parse(DiagramDiagnostic(message: error.description))
        } catch let SheetLayoutError.doesNotFit(report) {
            throw .parse(DiagramDiagnostic(message: message(for: report)))
        } catch SheetLayoutError.invalidRequest {
            throw .parse(DiagramDiagnostic(message: "the sheet size or preset is not admitted"))
        } catch let error as GraphicsError {
            throw .parse(DiagramDiagnostic(message: message(for: error)))
        } catch {
            throw .parse(DiagramDiagnostic(message: "the calendar cannot be drawn: \(error)"))
        }
    }

    /// A TG10 month sheet or year view: one base unit u, compensation as the document admits.
    nonisolated static func sheetScene(_ spec: TemporalDiagramSpec, _ sheet: TemporalSheetOptions, tokens: DesignTokens,
                                       theme: ThemeName, requested: Size?, measurer: any TextMeasurer) throws -> TemporalScene {
        guard let measurer = measurer as? any SheetTextMeasurer else {
            throw DiagramError.engine("sheet profiles need a measurer with cap heights")
        }
        let bridge = spec.presentation.bridge
        var size = requested ?? defaultSize(for: spec)
        let faces = try SheetTypefaces.standard(for: sheet.medium, fonts: tokens.theme(theme).fonts)
        let language = String(bridge.localeIdentifier.prefix(2))
        var marks = SheetMarks()
        if case let .annotation(values) = spec.content { marks.marks = values }
        switch spec.period {
        case .month(let month):
            let sheetMonth = try SheetMonth(month: month, bridge: bridge)
            if let preset = sheet.holidays { marks.holidays = try holidays(preset, period: month, language: language) }
            let renderer = MonthSheetRenderer(tokens: tokens, measurer: measurer)
            var preset = sheet.monthPreset.reserving(marks: !marks.marks.isEmpty,
                                                     legend: sheet.holidayNames ? marks.legendEntries(in: sheetMonth).map(\.text) : [])
            var entries: [CivilDate: [String]] = [:]
            if case let .content(lines) = spec.content {
                guard preset.numberPlacement == .topLeft, !sheet.list else {
                    throw TemporalSpecError("folio entries need the preset month-generous or wall-print", at: "/content")
                }
                entries = lines
                preset = preset.reserving(entries: lines)
            }
            var listPreset = MonthListPreset.standard
            listPreset.markReserve = !marks.marks.isEmpty
            func list(_ layout: MonthListLayout) throws -> TemporalScene {
                if case .highlight = spec.content {
                    throw TemporalSpecError("the month list draws no highlight", at: "/highlight")
                }
                return try MonthListRenderer(tokens: tokens, measurer: measurer)
                    .scene(layout, theme: theme, emphasizedWeekdays: sheet.emphasizedWeekdays, marks: marks)
            }
            if sheet.list {
                return try list(MonthListLayout(month: sheetMonth, preset: listPreset, medium: sheet.medium, size: size,
                                                fitting: sheet.fitting, faces: faces, measurer: measurer))
            }
            let layout: MonthSheetLayout
            if let extent = sheet.extent {
                layout = try MonthSheetLayout(month: sheetMonth, preset: preset, medium: sheet.medium, width: extent.width,
                                              height: extent.height, fitting: sheet.fitting, faces: faces, measurer: measurer)
            } else if sheet.followsFallback {
                switch try MonthSheetLayout.resolve(month: sheetMonth, preset: preset, medium: sheet.medium, size: size,
                                                    fitting: sheet.fitting, faces: faces, list: listPreset, measurer: measurer) {
                case .sheet(let solved): layout = solved
                case .list(let solved, _): return try list(solved)
                }
            } else {
                layout = try renderer.layout(month: sheetMonth, preset: preset, medium: sheet.medium, size: size,
                                             fitting: sheet.fitting, faces: faces)
            }
            let mode: MonthContentMode
            if case let .highlight(days, ranges) = spec.content { mode = .highlight(days: days, ranges: ranges) } else { mode = .structure }
            return try renderer.scene(layout, mode: mode, theme: theme, emphasizedWeekdays: sheet.emphasizedWeekdays, marks: marks,
                                      entries: entries)
        case .year(let year):
            if sheet.layout == .scroll { size = Size(width: size.width, height: 0) }
            if let preset = sheet.holidays {
                marks.holidays = try holidays(preset, period: CivilDate(calendarSystem: .gregorianISO, granule: .year(year)),
                                              language: language)
            }
            let renderer = YearSheetRenderer(tokens: tokens, measurer: measurer)
            let layout = try renderer.layout(months: try YearSheetRenderer.months(year: year, bridge: bridge),
                                             preset: sheet.yearPreset, medium: sheet.medium, size: size,
                                             mode: sheet.layout, fitting: sheet.fitting, faces: faces)
            return try renderer.scene(layout, theme: theme, emphasizedWeekdays: sheet.emphasizedWeekdays, marks: marks)
        case .dayWeek(let context):
            let days: SheetDayWeek = switch context {
            case .day(let day): try SheetDayWeek(day: day, bridge: bridge)
            case .isoWeek(let week): try SheetDayWeek(isoWeek: week, bridge: bridge)
            case .displayWeek(let day): try SheetDayWeek(weekContaining: day, bridge: bridge)
            }
            var content = DayWeekSheetContent(marks: marks.marks, emphasizedWeekdays: sheet.emphasizedWeekdays)
            if let preset = sheet.holidays {
                var all: [CivilDate: [String]] = [:]
                for month in Set(days.days.map { d -> CivilDate in
                    guard case let .day(y, m, _) = d.date.granule else { return d.date }
                    return try! CivilDate(calendarSystem: .gregorianISO, granule: .month(year: y, month: m))
                }) {
                    all.merge(try holidays(preset, period: month, language: language)) { a, _ in a }
                }
                let shown = Set(days.days.map(\.date))
                content.holidays = all.filter { shown.contains($0.key) }
            }
            if case let .content(lines) = spec.content {
                content.entries = lines.mapValues { $0.map(SheetEntry.parsing) }
            }
            var preset = sheet.dayWeekPreset
            preset.markReserve = !marks.marks.isEmpty
            let layout: DayWeekSheetLayout
            if let extent = sheet.extent {
                layout = try DayWeekSheetLayout(sheet: days, preset: preset, medium: sheet.medium, width: extent.width,
                                                height: extent.height, content: content, fitting: sheet.fitting, faces: faces, measurer: measurer)
            } else if sheet.followsFallback {
                layout = try DayWeekSheetLayout.resolve(sheet: days, preset: preset, medium: sheet.medium, size: size,
                                                        content: content, fitting: sheet.fitting, faces: faces, measurer: measurer).layout
            } else {
                layout = try DayWeekSheetLayout(sheet: days, preset: preset, medium: sheet.medium, size: size, content: content,
                                                fitting: sheet.fitting, faces: faces, measurer: measurer)
            }
            return try DayWeekSheetRenderer(tokens: tokens, measurer: measurer).scene(layout, theme: theme)
        default:
            throw TemporalSpecError("the period does not fit \(spec.profile.rawValue)", at: "/period")
        }
    }

    /// The bundled Observance R2 edition, loaded once.
    nonisolated static let observances: Result<CalendarPresetSeries, DiagramError> = {
        do { return .success(try CalendarPresetSeries.bundled(edition: .r2)) }
        catch { return .failure(.engine("loading the holiday presets: \(error)")) }
    }()

    /// Holidays of `preset` in a month or year period, by observed day. Rule projections
    /// (German, French and other statutory rules) are admitted; the source travels in the preset.
    nonisolated static func holidays(_ preset: String, period: CivilDate, language: String) throws -> [CivilDate: [String]] {
        let series = try observances.get()
        let range: CivilDateRange
        switch period.granule {
        case let .month(y, m):
            let last = try CalendarBridge(localeIdentifier: "en_US", displayFirstWeekday: .monday).days(in: period).last!
            range = try CivilDateRange(first: CivilDate(calendarSystem: .gregorianISO, granule: .day(year: y, month: m, day: 1)), last: last)
        case let .year(y):
            range = try CivilDateRange(first: CivilDate(calendarSystem: .gregorianISO, granule: .day(year: y, month: 1, day: 1)),
                                       last: CivilDate(calendarSystem: .gregorianISO, granule: .day(year: y, month: 12, day: 31)))
        default: throw TemporalSpecError("holidays need a month or a year", at: "/sheet/holidays")
        }
        do {
            let events = try series.events(presetID: preset, in: range, admission: .includeRuleProjections)
            let note = SheetMarks.substituteNote(language: language)
            return Dictionary(grouping: events, by: { $0.event.day }).mapValues { list in
                list.map { $0.event.occurrence == .substitute ? "\($0.event.label) \(note)" : $0.event.label }
            }
        } catch CalendarPresetError.outsideCoverage {
            throw TemporalSpecError("the holiday presets cover \(series.years.lowerBound) to \(series.years.upperBound)",
                                    at: "/sheet/holidays")
        }
    }

    /// Why a sheet did not fit, with the stage it would need and what to change.
    nonisolated static func message(for report: SheetLayoutReport) -> String {
        var parts = ["the sheet does not fit at a legible size"]
        if report.stage <= 4 {
            parts.append("it needs compensation stage \(report.stage), which the fitting policy does not admit")
        } else {
            parts.append("even stage 4 stays below the minimum size")
        }
        if let binding = report.binding, let deficit = report.deficit[binding] {
            parts.append("the \(binding.rawValue) is short by \(Int(deficit.rounded(.up))) pt")
        }
        if let suggestion = report.suggestion {
            parts.append("try the preset \(suggestion), a larger size or \"fallback\": \"chain\" at /sheet")
        }
        else { parts.append("try a larger size or fewer image zones") }
        return parts.joined(separator: "; ")
    }

    /// Why a calendar did not lay out, in words a document author can act on.
    nonisolated static func message(for error: GraphicsError) -> String {
        switch error {
        case .invalidViewport: "the size is too small for this profile and content"
        case .unsupportedMode: "this profile does not admit this content or orientation"
        case .invalidAnchor: "a highlighted, annotated or content date lies outside the calendar"
        case .annotationOverflow: "a day, or days close to each other, carry more marks than fit"
        case .textDoesNotFit: "a label or line does not fit its cell"
        case .invalidText: "a line is empty, too long or has control characters"
        case .artworkDoesNotFit: "an image is not JPEG or PNG, or its zone would crop away too much of it"
        }
    }

    /// Whether `prefix` is 1 to 64 ASCII letters, digits, `-` or `_`, starting with a letter.
    nonisolated static func isValidIDPrefix(_ prefix: String) -> Bool {
        let bytes = Array(prefix.utf8)
        func letter(_ byte: UInt8) -> Bool {
            (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(byte) || (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(byte)
        }
        return (1...64).contains(bytes.count) && letter(bytes[0]) && bytes.allSatisfy {
            letter($0) || (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) || $0 == UInt8(ascii: "-") || $0 == UInt8(ascii: "_")
        }
    }

    // MARK: Drawing

    #if canImport(CoreText) && canImport(CryptoKit)
    /// The pinned TG05 faces, loaded and verified once.
    nonisolated static let fonts: Result<PinnedCoreTextFonts, DiagramError> = {
        do { return .success(try PinnedCoreTextFonts.bundled(includeAstronomySymbols: true, catalogFaces: sheetFaces(.editorial))) } catch { return .failure(.engine("loading the pinned fonts: \(error)")) }
    }()
    /// The faces of the rounded themes, loaded with the first calendar that needs them.
    nonisolated static let roundedFonts: Result<PinnedCoreTextFonts, DiagramError> = {
        do {
            return .success(try PinnedCoreTextFonts.bundled(includeAstronomySymbols: true, catalogFaces: sheetFaces(.rounded)))
        } catch FontQualificationError.packNotLinked(let pack) {
            return .failure(.engine("the rounded themes draw with Inter; link the \(pack) pack of Swift-Fonts (FontPackSans)"))
        } catch {
            return .failure(.engine("loading the fonts of the rounded themes: \(error)"))
        }
    }()
    /// The faces of document styles, by family. A document uses one or two, so the few stay loaded.
    private nonisolated static let styled = Mutex<[ThemeFonts: Result<PinnedCoreTextFonts, DiagramError>]>([:])
    nonisolated static func styledFonts(_ faces: ThemeFonts) -> Result<PinnedCoreTextFonts, DiagramError> {
        if let known = styled.withLock({ $0[faces] }) { return known }
        let loaded: Result<PinnedCoreTextFonts, DiagramError>
        do {
            loaded = .success(try PinnedCoreTextFonts.bundled(includeAstronomySymbols: true, catalogFaces: [faces.text, faces.medium, faces.display]))
        } catch {
            loaded = .failure(.engine("loading the font of the document style: \(error)"))
        }
        styled.withLock { fonts in
            if fonts.count >= 8 { fonts.removeAll() }
            fonts[faces] = loaded
        }
        return loaded
    }
    private nonisolated static func sheetFaces(_ theme: ThemeName) -> Set<String> {
        SheetTypefaces.standard(for: .screen, theme: theme).all.union(SheetTypefaces.standard(for: .print(viewingDistance: 1), theme: theme).all)
    }
    #else
    nonisolated static let fonts: Result<Void, DiagramError> = .failure(.engine("temporal calendars need CoreText to draw"))
    #endif

    /// Draws a request synchronously on the calling thread: outlined SVG and one PDF page. Without
    /// CoreText the result is `DiagramError/engine(_:)`.
    public nonisolated static func artwork(for request: DiagramRequest, finish: CalendarFinish = .refined) -> Result<DiagramArtwork, DiagramError> {
        do throws(DiagramError) {
            #if canImport(CoreText) && canImport(CryptoKit)
            // A document that does not parse fails below, with its own message.
            let spec = try? TemporalDiagramSpec(json: request.source)
            let fonts: PinnedCoreTextFonts
            if spec?.theme?.isRounded == true {
                fonts = try roundedFonts.get()
            } else if spec?.theme == nil, let faces = styleFonts(for: request.style) {
                fonts = try styledFonts(faces).get()
            } else {
                fonts = try Self.fonts.get()
            }
            let scene = try scene(for: request, measurer: fonts, finish: finish)
            let svg: String, pdf: Data
            do {
                svg = try fonts.renderOutlined(scene, idPrefix: request.idPrefix.map { $0 + "-" } ?? "")
            } catch let error as FontQualificationError where [.unadmittedGlyphRun, .missingOutline, .invalidMetrics, .unsupportedStack].contains(error) {
                throw DiagramError.parse(DiagramDiagnostic(message: "a label cannot be drawn with the pinned fonts (\(error))"))
            } catch {
                throw DiagramError.engine("drawing the SVG: \(error)")
            }
            do {
                pdf = try fonts.renderPDF(scene)
            } catch {
                throw DiagramError.engine("drawing the PDF: \(error)")
            }
            return .success(DiagramArtwork(language: .temporal, pdf: pdf, svg: svg, width: scene.size.width,
                                           height: scene.size.height, engineVersion: engineVersion))
            #else
            _ = (request, finish)
            try fonts.get()
            throw DiagramError.engine("temporal calendars need CoreText to draw")
            #endif
        } catch {
            return .failure(error)
        }
    }
}
