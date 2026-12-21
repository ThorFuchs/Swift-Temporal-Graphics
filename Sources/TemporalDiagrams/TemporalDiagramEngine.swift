// SPDX-License-Identifier: Apache-2.0
import DiagramKit
import Foundation
import TemporalCore
import TemporalDesign
import TemporalFoundation
import TemporalGraphics
import TemporalSVG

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
/// - Everything is drawn natively, off the main actor, with the pinned Noto faces of the TG05 font
///   lock: no WebKit, JavaScript, network or installed fonts. Text becomes glyph outlines in both
///   the SVG and the PDF, so the artwork looks the same everywhere.
/// - `DiagramRequest/style` is not applied yet: calendars draw with the A0 theme tokens. The
///   request's `idPrefix` is validated; the SVG has no IDs to prefix.
/// - Drawing needs CoreText (Apple platforms). Elsewhere ``render(_:)`` reports
///   `DiagramError/engine(_:)`, while ``scene(for:measurer:)`` still lays calendars out with any
///   ``TextMeasurer``.
@MainActor
public final class TemporalDiagramEngine: DiagramEngine {
    /// The version of the engine's output. It changes whenever the artwork for an equal request
    /// can change, so it belongs in every persistent cache key.
    public nonisolated static let engineVersion = "temporal-graphics-0.1.0"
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
        }
    }

    /// Parses, projects and lays out a request with `measurer`, synchronously on the calling
    /// thread. Available on every platform.
    public nonisolated static func scene(for request: DiagramRequest, measurer: any TextMeasurer)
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
        let tokens = try tokens.get()
        let theme = spec.theme(for: request.appearance)
        let requested = spec.size ?? request.chartSize.map { Size(width: $0.width, height: $0.height) }
        do {
            switch spec.period {
            case .month(let month):
                let projection = try MonthProjection(month: month, bridge: spec.presentation.bridge,
                                                     mutedWeekdays: spec.mutedWeekdays)
                let mode: MonthContentMode = switch spec.content {
                case .structure: .structure
                case let .highlight(days, ranges): .highlight(days: days, ranges: ranges)
                case let .annotation(marks): .annotation(marks)
                case let .content(lines): .content(lines.mapValues { $0.joined(separator: "\n") })
                }
                return try MonthRenderer(tokens: tokens, measurer: measurer).scene(
                    projection: projection, profile: spec.profile == .monthFolio ? .folio : .grid, mode: mode, theme: theme,
                    size: requested ?? defaultSize(for: spec, rows: projection.rows))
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
                return try DayWeekRenderer(tokens: tokens, measurer: measurer).scene(
                    projection: projection, profile: profile, mode: mode, theme: theme,
                    size: requested ?? defaultSize(for: spec), orientation: spec.orientation)
            }
        } catch let error as TemporalSpecError {
            throw .parse(DiagramDiagnostic(message: error.description))
        } catch let error as GraphicsError {
            throw .parse(DiagramDiagnostic(message: message(for: error)))
        } catch {
            throw .parse(DiagramDiagnostic(message: "the calendar cannot be drawn: \(error)"))
        }
    }

    /// Why a calendar did not lay out, in words a document author can act on.
    nonisolated static func message(for error: GraphicsError) -> String {
        switch error {
        case .invalidViewport: "the size is too small for this profile and content"
        case .unsupportedMode: "this profile does not admit this content or orientation"
        case .invalidAnchor: "a highlighted, annotated or content date lies outside the calendar"
        case .annotationOverflow: "a day carries more marks than fit"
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
        do { return .success(try PinnedCoreTextFonts.bundled()) } catch { return .failure(.engine("loading the pinned fonts: \(error)")) }
    }()
    #else
    nonisolated static let fonts: Result<Void, DiagramError> = .failure(.engine("temporal calendars need CoreText to draw"))
    #endif

    /// Draws a request synchronously on the calling thread: outlined SVG and one PDF page. Without
    /// CoreText the result is `DiagramError/engine(_:)`.
    public nonisolated static func artwork(for request: DiagramRequest) -> Result<DiagramArtwork, DiagramError> {
        do throws(DiagramError) {
            #if canImport(CoreText) && canImport(CryptoKit)
            let fonts = try fonts.get()
            let scene = try scene(for: request, measurer: fonts)
            let svg: String, pdf: Data
            do {
                svg = try fonts.renderOutlined(scene)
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
            _ = request
            try fonts.get()
            throw DiagramError.engine("temporal calendars need CoreText to draw")
            #endif
        } catch {
            return .failure(error)
        }
    }
}
