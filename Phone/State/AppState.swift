import Foundation
import Observation

enum VitalTab: String, CaseIterable, Identifiable, Sendable {
    case vitals
    case journal
    case timeline
    case stress
    case activity

    var id: String { rawValue }

    var title: String {
        switch self {
        case .vitals: return "Vitals"
        case .journal: return "Journal"
        case .timeline: return "Timeline"
        case .stress: return "Stress"
        case .activity: return "Activity"
        }
    }

    var systemImage: String {
        switch self {
        case .vitals: return "heart.text.square.fill"
        case .journal: return "book.closed.fill"
        case .timeline: return "bolt.horizontal.fill"
        case .stress: return "waveform.path.ecg"
        case .activity: return "figure.run"
        }
    }
}

enum VitalsSubmode: String, CaseIterable, Identifiable, Sendable {
    case calculations
    case rawAudit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .calculations: return "Cálculos (A3)"
        case .rawAudit: return "Brutos (A2)"
        }
    }
}

@Observable
@MainActor
final class AppState {
    var selectedTab: VitalTab
    var vitalsSubmode: VitalsSubmode = .calculations
    var selectedDate: Date
    var isMockMode: Bool
    var isProfileSheetPresented: Bool = false

    private(set) var authResult: HealthAuthResult?
    private(set) var stepsResult: StepsReadResult?
    private(set) var rawMetrics: RawDayMetrics?
    private(set) var computedSummary: ComputedDaySummary?
    private(set) var persistenceSnapshot: PersistenceSnapshot
    private(set) var isBusy: Bool = false
    private(set) var isLoadingRawMetrics: Bool = false
    private(set) var manualReloadNonce: Int = 0
    private(set) var lastCacheClearDate: Date?

    private let persistence: AppPersistence
    private let healthKitSource: HealthKitDataSource
    private let mockSource: MockDataSource
    private let summaryCache: DailySummaryCache
    private let calendar: Calendar

    private static let ptBRDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "dd MMM"
        return formatter
    }()

    init(
        persistence: AppPersistence,
        summaryCache: DailySummaryCache = DailySummaryCache(),
        arguments: [String] = ProcessInfo.processInfo.arguments,
        calendar: Calendar = .current
    ) {
        self.persistence = persistence
        self.healthKitSource = HealthKitDataSource()
        self.mockSource = MockDataSource()
        self.summaryCache = summaryCache
        self.calendar = calendar
        self.selectedDate = calendar.startOfDay(for: Date())
        self.isMockMode = arguments.contains("-useMockData")
        self.selectedTab = Self.parseInitialTab(from: arguments) ?? .vitals
        self.persistenceSnapshot = persistence.snapshot()
    }

    private var activeSource: any HealthDataSource {
        isMockMode ? mockSource : healthKitSource
    }

    var modeLabel: String {
        activeSource.isMock ? "Mock" : "Real / HealthKit"
    }

    var reloadKey: String {
        "\(Int(selectedDate.timeIntervalSince1970))-\(isMockMode)-\(manualReloadNonce)"
    }

    var isToday: Bool {
        calendar.isDateInToday(selectedDate)
    }

    var daysOffsetFromToday: Int {
        let todayStart = calendar.startOfDay(for: Date())
        let selectedStart = calendar.startOfDay(for: selectedDate)
        let components = calendar.dateComponents([.day], from: selectedStart, to: todayStart)
        return max(0, components.day ?? 0)
    }

    var formattedSelectedDate: String {
        if calendar.isDateInToday(selectedDate) {
            return "Hoje"
        }
        if calendar.isDateInYesterday(selectedDate) {
            return "Ontem"
        }
        return Self.ptBRDateFormatter.string(from: selectedDate)
            .replacingOccurrences(of: ".", with: "")
    }

    var batteryPreviewValue: Int? {
        computedSummary?.bodyBattery.left
    }

    var batteryProgress: Double {
        guard let value = batteryPreviewValue else { return 0 }
        return min(max(Double(value) / 100.0, 0), 1)
    }

    var batteryDisplayText: String {
        batteryPreviewValue.map(String.init) ?? "--"
    }

    func goToPreviousDay() {
        guard let previous = calendar.date(byAdding: .day, value: -1, to: selectedDate) else {
            return
        }
        selectedDate = calendar.startOfDay(for: previous)
    }

    func goToNextDay() {
        guard !isToday else { return }
        guard let next = calendar.date(byAdding: .day, value: 1, to: selectedDate) else {
            return
        }
        let todayStart = calendar.startOfDay(for: Date())
        let candidate = calendar.startOfDay(for: next)
        selectedDate = min(candidate, todayStart)
    }

    func triggerManualReload() {
        manualReloadNonce += 1
    }

    func loadRawMetrics() async {
        let targetDate = selectedDate
        let targetMock = isMockMode
        let source = activeSource
        let now = Date()

        isLoadingRawMetrics = true
        defer { isLoadingRawMetrics = false }

        let fetchedRaw = await source.fetchRawMetrics(for: targetDate)
        guard !Task.isCancelled else { return }
        guard selectedDate == targetDate && isMockMode == targetMock else { return }

        rawMetrics = fetchedRaw

        if calendar.isDateInToday(targetDate), let steps = fetchedRaw.steps {
            stepsResult = StepsReadResult(
                steps: steps,
                startDate: calendar.startOfDay(for: targetDate),
                endDate: fetchedRaw.fetchedAt,
                errorDescription: fetchedRaw.metricErrors["Passos"],
                sourceLabel: targetMock ? "Mock (dados sintéticos)" : "HealthKit (.cumulativeSum)"
            )
        }

        // Para dias passados fechados, reaproveita resumo em cache quando já disponível
        if let cachedSummary = summaryCache.loadComputedSummary(
            for: targetDate,
            isMock: targetMock,
            referenceNow: now,
            calendar: calendar
        ) {
            computedSummary = cachedSummary
            return
        }

        // Carregar histórico de 30 dias anteriores usando cache em disco para evitar reconsultas
        let historyDays = 30
        let targetDayStart = calendar.startOfDay(for: targetDate)
        let expectedKeys: [String] = stride(from: historyDays, through: 1, by: -1).compactMap { offset in
            guard let d = calendar.date(byAdding: .day, value: -offset, to: targetDayStart) else {
                return nil
            }
            return DayKey.string(for: d, calendar: calendar)
        }

        let cachedBaselines = summaryCache.loadBaselineSamples(for: expectedKeys, isMock: targetMock)
        var mergedByKey = cachedBaselines
        var fetchedCount = 0

        if cachedBaselines.count < expectedKeys.count {
            let fetchedHistory = await source.fetchBaselineHistory(endingAt: targetDayStart, days: historyDays)
            guard !Task.isCancelled else { return }
            guard selectedDate == targetDate && isMockMode == targetMock else { return }

            var newlyFetched: [DailyBaselineSample] = []
            for sample in fetchedHistory {
                if mergedByKey[sample.dayKey] == nil {
                    mergedByKey[sample.dayKey] = sample
                    newlyFetched.append(sample)
                }
            }
            fetchedCount = newlyFetched.count
            summaryCache.saveBaselineSamples(
                newlyFetched,
                isMock: targetMock,
                referenceNow: now,
                calendar: calendar
            )
        }

        let orderedHistory = expectedKeys.compactMap { mergedByKey[$0] }
        let previousBattery = summaryCache.loadPreviousDayEndingBattery(
            before: targetDate,
            isMock: targetMock,
            referenceNow: now,
            calendar: calendar
        )

        let summary = BiometricPipeline.compute(
            rawMetrics: fetchedRaw,
            history: orderedHistory,
            previousDayEndingBattery: previousBattery,
            isMock: targetMock,
            cachedHistoryDaysCount: cachedBaselines.count,
            fetchedHistoryDaysCount: fetchedCount,
            now: now,
            calendar: calendar
        )

        computedSummary = summary
        summaryCache.saveComputedSummary(summary, referenceNow: now, calendar: calendar)
    }

    func requestAuthorization() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }

        let source = activeSource
        authResult = await source.requestAuthorization()
    }

    func requestAuthorizationAndReload() async {
        await requestAuthorization()
        await loadRawMetrics()
    }

    func fetchTodaySteps() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }

        let source = activeSource
        stepsResult = await source.fetchTodaySteps()
    }

    func toggleMode() {
        isMockMode.toggle()
        authResult = nil
        stepsResult = nil
        rawMetrics = nil
        computedSummary = nil
    }

    func clearAllCache() {
        summaryCache.clearAll()
        lastCacheClearDate = Date()
        computedSummary = nil
        triggerManualReload()
    }

    func recordManualCheck() {
        persistenceSnapshot = persistence.recordManualCheck()
    }

    private static func parseInitialTab(from arguments: [String]) -> VitalTab? {
        guard let flagIndex = arguments.firstIndex(of: "-initialTab") else {
            return nil
        }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else { return nil }
        let raw = arguments[valueIndex].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return VitalTab(rawValue: raw)
    }
}
