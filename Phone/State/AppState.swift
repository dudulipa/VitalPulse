import Foundation
import Observation

enum VitalTab: String, CaseIterable, Identifiable, Sendable {
    case home
    case biology
    case stress
    case activity

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .biology: return "Biology"
        case .stress: return "Stress"
        case .activity: return "Activity"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .biology: return "figure.mind.and.body"
        case .stress: return VitalIcon.stress.rawValue
        case .activity: return "figure.run"
        }
    }
}

enum BiologySection: String, CaseIterable, Identifiable, Sendable {
    case overview
    case biologicalAge

    var id: String { rawValue }
}

enum VitalsLayoutMode: String, Sendable {
    case grid
    case compact

    var next: VitalsLayoutMode {
        self == .grid ? .compact : .grid
    }

    var toggleIconName: String {
        self == .grid ? "list.bullet" : "square.grid.2x2"
    }

    var toggleAccessibilityLabel: String {
        self == .grid ? "Alternar para modo compacto" : "Alternar para modo grade"
    }
}

struct HistoryModalRequest: Identifiable, Equatable {
    let id: String
    let metric: HistoryMetricKind
    let currentDayInputs: [MetricInputItem]

    init(metric: HistoryMetricKind, currentDayInputs: [MetricInputItem] = []) {
        self.id = metric.id
        self.metric = metric
        self.currentDayInputs = currentDayInputs
    }
}

@Observable
@MainActor
final class AppState {
    private static let layoutModeKey = "vitalpulse.ui.vitalsLayoutMode"
    static let themeModeDefaultsKey = "vitalpulse.ui.themeMode"
    static let allowAwakeMicroRechargeDefaultsKey = "vitalpulse.battery.allowAwakeMicroRecharge"

    var selectedTab: VitalTab
    var selectedDate: Date
    var isMockMode: Bool
    var isProfileSheetPresented: Bool = false
    var isReadinessSheetPresented: Bool = false
    var isAssistantSheetPresented: Bool = false
    var isActivityStatusSheetPresented: Bool = false
    var isBodyBatteryDetailPresented: Bool = false
    var isDatePickerSheetPresented: Bool = false
    var selectedBiologySection: BiologySection = .biologicalAge
    var shouldScrollBiologyToDrivers: Bool = false
    var shouldScrollHomeToMonitor: Bool = false
    var shouldScrollStressToMatrix: Bool = false
    /// Zona forçada no palco hero da aba Stress via `-stressMockZone` (só junto com `-useMockData`).
    let stressMockZoneOverride: StressMoodLevel?
    var shouldScrollActivityToList: Bool = false
    /// Contexto semanal do Coach a ser injetado no chat quando o usuário toca no balão da aba Activity.
    var pendingCoachChatSeed: CoachChatSeed?
    var shouldShowMockChatPreview: Bool = false
    var selectedStressPatternRange: StressPatternRange = .days7
    var selectedActivityPeriod: ActivityPeriodFilter = .days30
    var selectedWorkoutForDetail: RawWorkoutSummary?
    var activeHistoryRequest: HistoryModalRequest?
    var selectedHistoryRange: HistoryRange = .days30
    var activityStatusRecord: ActivityStatusRecord {
        didSet {
            if !launchedWithMockData {
                activityStatusRecord.save(to: defaults)
            }
        }
    }
    var localProfile: BiologyLocalProfile {
        didSet {
            if !launchedWithMockData {
                localProfile.save(to: defaults)
            }
        }
    }
    var phenoAgeLabInput: PhenoAgeLabInput? {
        didSet {
            if !launchedWithMockData {
                if let input = phenoAgeLabInput {
                    input.save(to: defaults)
                } else {
                    PhenoAgeLabInput.clear(from: defaults)
                }
            }
        }
    }
    var vitalsLayoutMode: VitalsLayoutMode {
        didSet {
            defaults.set(vitalsLayoutMode.rawValue, forKey: Self.layoutModeKey)
        }
    }
    var selectedTheme: AppThemeMode {
        didSet {
            defaults.set(selectedTheme.rawValue, forKey: Self.themeModeDefaultsKey)
            if oldValue != selectedTheme && canPublishToWatch {
                PhoneWatchSyncManager.shared.publishThemeUpdate(themeAccentModeRaw: selectedTheme.rawValue)
            }
        }
    }
    var eightBitSoundEnabled: Bool {
        didSet {
            defaults.set(eightBitSoundEnabled, forKey: ChiptuneSoundEngine.defaultsKey)
            ChiptuneSoundEngine.shared.isEnabled = eightBitSoundEnabled
        }
    }

    func playEightBitSound(_ effect: ChiptuneEffect) {
        guard selectedTheme == .eightBit, eightBitSoundEnabled else { return }
        ChiptuneSoundEngine.shared.isEnabled = eightBitSoundEnabled
        ChiptuneSoundEngine.shared.play(effect, themeMode: selectedTheme)
    }
    var allowAwakeMicroRecharge: Bool {
        didSet {
            defaults.set(allowAwakeMicroRecharge, forKey: Self.allowAwakeMicroRechargeDefaultsKey)
            if oldValue != allowAwakeMicroRecharge {
                summaryCache.clearAll()
                computedSummary = nil
                loadedDayKey = nil
                triggerManualReload()
                triggerDayLoad(force: true)
            }
        }
    }

    var themePalette: ThemePalette {
        ThemePalette.forMode(selectedTheme)
    }

    private(set) var authResult: HealthAuthResult?
    private(set) var stepsResult: StepsReadResult?
    private(set) var rawMetrics: RawDayMetrics?
    private(set) var computedSummary: ComputedDaySummary?
    private(set) var persistenceSnapshot: PersistenceSnapshot
    private(set) var userGoals: UserGoals
    private(set) var journalRevision: Int = 0
    private(set) var journalLastModifiedAt: Date?
    private(set) var isBusy: Bool = false
    private(set) var isLoadingRawMetrics: Bool = false
    private(set) var manualReloadNonce: Int = 0
    private(set) var lastCacheClearDate: Date?
    private(set) var activityWorkouts: [RawWorkoutSummary] = []
    private(set) var isLoadingActivityWorkouts: Bool = false
    private(set) var activeWorkoutDetail: WorkoutDetailData?
    private(set) var isLoadingWorkoutDetail: Bool = false
    private(set) var historyBaselineSamples: [DailyBaselineSample] = []
    private(set) var historyDailySummaries: [String: ComputedDaySummary] = [:]
    private(set) var isLoadingHistory: Bool = false

    /// `true` somente quando o processo foi lançado com `-useMockData` (CI/screenshots).
    /// Alternar para Mock dentro do app nunca publica dados sintéticos no Apple Watch.
    private let launchedWithMockData: Bool
    private var shouldAutoOpenFirstWorkoutDetail: Bool
    private var shouldAutoOpenReadinessSheet: Bool
    private var shouldAutoOpenActivityStatusSheet: Bool
    private var shouldAutoOpenBatteryDetail: Bool
    private var shouldAutoOpenAIChat: Bool
    private var shouldAutoOpenDatePickerSheet: Bool
    private var pendingLaunchHistoryMetric: HistoryMetricKind?
    private var loadedHistoryAnchorKey: String?
    private var loadedHistoryDays: Int = 0
    private var watchSyncHistorySamples: [DailyBaselineSample] = []

    private let persistence: AppPersistence
    private let healthKitSource: HealthKitDataSource
    private let mockSource: MockDataSource
    private let mockScenario: MockDataScenario
    private let summaryCache: DailySummaryCache
    private let realJournalStore: JournalStore
    private let mockJournalStore: JournalStore
    private let defaults: UserDefaults
    private let calendar: Calendar

    private var loadDayTask: Task<Void, Never>?
    private var loadedDayKey: String?
    private var loadedDayMockMode: Bool?
    private var loadedDaySleepTarget: Int?
    private var loadedDayMicroRecharge: Bool?
    private var loadedDayMaxHR: Int?
    private var loadedActivityKey: String?

    private static let ptBRDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "d MMM"
        return formatter
    }()

    private static let ptBRFullLongDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "d 'de' MMMM 'de' yyyy"
        return formatter
    }()

    private static let ptBRWeekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "EEEE"
        return formatter
    }()

    init(
        persistence: AppPersistence,
        summaryCache: DailySummaryCache = DailySummaryCache(),
        journalStore: JournalStore = JournalStore(),
        defaults: UserDefaults = .standard,
        arguments: [String] = ProcessInfo.processInfo.arguments,
        calendar: Calendar = .current
    ) {
        let mockEnabled = arguments.contains("-useMockData")
        let parsedScenario = mockEnabled ? MockDataScenario.parse(from: arguments) : .normal

        self.persistence = persistence
        self.healthKitSource = HealthKitDataSource()
        self.mockScenario = parsedScenario
        self.mockSource = MockDataSource(scenario: parsedScenario)
        self.summaryCache = summaryCache
        self.realJournalStore = journalStore
        self.mockJournalStore = parsedScenario == .empty
            ? JournalStore(
                baseURL: FileManager.default.temporaryDirectory
                    .appendingPathComponent("VitalPulseMockEmptyJournal-\(UUID().uuidString)", isDirectory: true)
            )
            : JournalStore.makeMockDemoStore(for: Date(), calendar: calendar)
        self.defaults = defaults
        self.calendar = calendar

        self.selectedDate = calendar.startOfDay(for: Date())
        self.isMockMode = mockEnabled
        self.launchedWithMockData = mockEnabled
        self.selectedTab = Self.parseInitialTab(from: arguments) ?? .home
        self.shouldAutoOpenFirstWorkoutDetail = arguments.contains("-openFirstWorkoutDetail")
        self.shouldAutoOpenReadinessSheet = arguments.contains("-openReadinessSheet")
        self.shouldAutoOpenActivityStatusSheet = arguments.contains("-openActivityStatusSheet")
        self.shouldAutoOpenBatteryDetail = arguments.contains("-openBatteryDetail")
        self.shouldAutoOpenAIChat = arguments.contains("-openAIChat")
        self.shouldAutoOpenDatePickerSheet = arguments.contains("-openDatePickerSheet")
        self.shouldShowMockChatPreview = mockEnabled && arguments.contains("-openAIChat")
        self.pendingLaunchHistoryMetric = Self.parseOpenHistoryMetric(from: arguments)
        let parsedBioArg = Self.parseBiologySection(from: arguments)
        self.selectedBiologySection = parsedBioArg.section
        self.shouldScrollBiologyToDrivers = parsedBioArg.scrollToDrivers
        self.shouldScrollHomeToMonitor = arguments.contains("-homeScrollToMonitor")
        self.shouldScrollStressToMatrix = arguments.contains("-stressScrollToMatrix")
        self.stressMockZoneOverride = mockEnabled ? Self.parseStressMockZone(from: arguments) : nil
        self.shouldScrollActivityToList = arguments.contains("-activityScrollToList")
        self.activityStatusRecord = mockEnabled ? .default : ActivityStatusRecord.load(from: defaults)
        self.localProfile = mockEnabled ? .default : BiologyLocalProfile.load(from: defaults)
        self.phenoAgeLabInput = mockEnabled ? nil : PhenoAgeLabInput.load(from: defaults)
        self.persistenceSnapshot = persistence.snapshot()

        if let rawLayout = defaults.string(forKey: Self.layoutModeKey),
           let parsedLayout = VitalsLayoutMode(rawValue: rawLayout) {
            self.vitalsLayoutMode = parsedLayout
        } else {
            self.vitalsLayoutMode = .grid
        }

        if let argTheme = Self.parseAppTheme(from: arguments) {
            self.selectedTheme = argTheme
        } else if let rawTheme = defaults.string(forKey: Self.themeModeDefaultsKey),
                  let storedTheme = AppThemeMode.parse(from: rawTheme) {
            self.selectedTheme = storedTheme
        } else {
            self.selectedTheme = .megaDark
        }

        self.allowAwakeMicroRecharge = defaults.bool(forKey: Self.allowAwakeMicroRechargeDefaultsKey)
        let initialEightBitSound = defaults.bool(forKey: ChiptuneSoundEngine.defaultsKey)
        self.eightBitSoundEnabled = initialEightBitSound

        let initialJournal = mockEnabled ? self.mockJournalStore : self.realJournalStore
        self.userGoals = initialJournal.goals
        self.journalLastModifiedAt = initialJournal.lastModifiedAt

        ChiptuneSoundEngine.shared.isEnabled = initialEightBitSound
    }

    private var activeSource: any HealthDataSource {
        isMockMode ? mockSource : healthKitSource
    }

    private var activeJournalStore: JournalStore {
        isMockMode ? mockJournalStore : realJournalStore
    }

    var modeLabel: String {
        activeSource.isMock ? "Mock" : "Real / HealthKit"
    }

    private var shouldUseDiskCache: Bool {
        !(isMockMode && mockScenario != .normal)
    }

    var currentDayHasBiometricData: Bool {
        guard let raw = rawMetrics else { return false }
        return raw.sleepSummary.totalAsleepMinutes > 0
            || !raw.naps.isEmpty
            || raw.restingHeartRateBpm != nil
            || raw.sleepHeartRateAvgBpm != nil
            || !raw.hrvSamples.isEmpty
            || raw.heartRateSummary.sampleCount > 0
            || raw.respiratoryRateSummary.sampleCount > 0
            || raw.oxygenSaturationPercent != nil
            || raw.wristTemperatureCelsius != nil
            || (raw.steps ?? 0) > 0
            || (raw.activeEnergyKcal ?? 0) > 0
            || !raw.workouts.isEmpty
    }

    var effectiveActivityStatus: ActivityStatus {
        activityStatusRecord.effectiveStatus(on: selectedDate, calendar: calendar)
    }

    var formattedHeaderDayLabel: String {
        if calendar.isDateInToday(selectedDate) {
            return "Hoje"
        }
        if calendar.isDateInYesterday(selectedDate) {
            return "Ontem"
        }
        return Self.ptBRWeekdayFormatter.string(from: selectedDate).capitalized
    }

    var formattedHeaderDayMonth: String {
        Self.ptBRDateFormatter.string(from: selectedDate)
            .replacingOccurrences(of: ".", with: "")
    }

    var formattedFullLongDate: String {
        Self.ptBRFullLongDateFormatter.string(from: selectedDate)
    }

    func dynamicGreeting(now: Date = Date()) -> String {
        let hour = calendar.component(.hour, from: now)
        let prefix: String
        switch hour {
        case 5..<12: prefix = "Bom dia"
        case 12..<18: prefix = "Boa tarde"
        default: prefix = "Boa noite"
        }
        let firstName = localProfile.trimmedFirstName
        return firstName.isEmpty ? "\(prefix)!" : "\(prefix), \(firstName)!"
    }

    func updateActivityStatus(_ status: ActivityStatus, duration: ActivityStatusDuration) {
        activityStatusRecord = ActivityStatusRecord(
            status: status,
            duration: duration,
            updatedAt: Date()
        )
    }

    var selectedDayKey: String {
        DayKey.string(for: selectedDate, calendar: calendar)
    }

    var currentJournalEntry: DailyJournalEntry {
        _ = journalRevision
        return activeJournalStore.entry(for: selectedDayKey)
    }

    var reloadKey: String {
        "\(Int(selectedDate.timeIntervalSince1970))-\(isMockMode)-\(userGoals.sleepTargetMinutes)-\(userGoals.maxHeartRateBpm)-\(allowAwakeMicroRecharge)-\(manualReloadNonce)"
    }

    var activityReloadKey: String {
        "\(selectedActivityPeriod.rawValue)-\(isMockMode)-\(manualReloadNonce)"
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
        guard currentDayHasBiometricData else { return nil }
        return computedSummary?.bodyBattery.left
    }

    var batteryProgress: Double {
        guard let value = batteryPreviewValue else { return 0 }
        return min(max(Double(value) / 100.0, 0), 1)
    }

    var batteryDisplayText: String {
        batteryPreviewValue.map(String.init) ?? "--"
    }

    func toggleVitalsLayoutMode() {
        vitalsLayoutMode = vitalsLayoutMode.next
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

    // MARK: - Journal & Goals Actions

    func updateGoals(_ newGoals: UserGoals) {
        let previousSleepTarget = userGoals.sleepTargetMinutes
        let previousMaxHR = userGoals.maxHeartRateBpm
        activeJournalStore.updateGoals(newGoals)
        userGoals = activeJournalStore.goals
        journalLastModifiedAt = activeJournalStore.lastModifiedAt
        journalRevision += 1

        if userGoals.sleepTargetMinutes != previousSleepTarget || userGoals.maxHeartRateBpm != previousMaxHR {
            summaryCache.clearAll()
            computedSummary = nil
            loadedDayKey = nil
            triggerManualReload()
        }
    }

    func toggleJournalTag(_ tagID: String) {
        activeJournalStore.toggleTag(tagID, for: selectedDayKey)
        journalLastModifiedAt = activeJournalStore.lastModifiedAt
        journalRevision += 1
        publishWatchJournalIfEligible()
    }

    func updateJournalNote(_ note: String) {
        let current = activeJournalStore.entry(for: selectedDayKey)
        guard current.note != note else { return }
        activeJournalStore.updateNote(note, for: selectedDayKey)
        journalLastModifiedAt = activeJournalStore.lastModifiedAt
        journalRevision += 1
    }

    func updateMorningFeeling(_ score: Int?) {
        let current = activeJournalStore.entry(for: selectedDayKey)
        let target = (current.morningFeelingScore == score) ? nil : score
        activeJournalStore.updateMorningFeeling(target, for: selectedDayKey)
        journalLastModifiedAt = activeJournalStore.lastModifiedAt
        journalRevision += 1
    }

    func updateEveningFeeling(_ score: Int?) {
        let current = activeJournalStore.entry(for: selectedDayKey)
        let target = (current.eveningFeelingScore == score) ? nil : score
        activeJournalStore.updateEveningFeeling(target, for: selectedDayKey)
        journalLastModifiedAt = activeJournalStore.lastModifiedAt
        journalRevision += 1
    }

    func updateHooperField(
        fatigue: Int? = nil,
        stress: Int? = nil,
        soreness: Int? = nil,
        sleepQuality: Int? = nil
    ) {
        let current = activeJournalStore.entry(for: selectedDayKey)
        var hooper = current.hooperCheckIn ?? HooperCheckIn()
        if let fatigue {
            hooper.fatigue = (hooper.fatigue == fatigue) ? nil : fatigue
        }
        if let stress {
            hooper.stress = (hooper.stress == stress) ? nil : stress
        }
        if let soreness {
            hooper.soreness = (hooper.soreness == soreness) ? nil : soreness
        }
        if let sleepQuality {
            hooper.sleepQuality = (hooper.sleepQuality == sleepQuality) ? nil : sleepQuality
        }
        activeJournalStore.updateHooperCheckIn(hooper.isEmpty ? nil : hooper, for: selectedDayKey)
        journalLastModifiedAt = activeJournalStore.lastModifiedAt
        journalRevision += 1
        publishWatchJournalIfEligible()
    }

    func exportJournalJSONData() throws -> Data {
        try activeJournalStore.exportJSONData()
    }

    func importJournalJSONData(
        _ data: Data,
        strategy: JournalImportStrategy
    ) throws -> JournalImportReport {
        let previousSleepTarget = userGoals.sleepTargetMinutes
        let report = try activeJournalStore.importJSONData(data, strategy: strategy)
        userGoals = activeJournalStore.goals
        journalLastModifiedAt = activeJournalStore.lastModifiedAt
        journalRevision += 1
        publishWatchJournalIfEligible()

        if userGoals.sleepTargetMinutes != previousSleepTarget {
            summaryCache.clearAll()
            computedSummary = nil
            triggerManualReload()
        }
        return report
    }

    // MARK: - HealthKit & Pipeline Loading (with Task Cancellation & Off-Main-Thread Cache I/O)

    func triggerDayLoad(force: Bool = false) {
        if !force,
           loadedDayKey == selectedDayKey,
           loadedDayMockMode == isMockMode,
           loadedDaySleepTarget == userGoals.sleepTargetMinutes,
           loadedDayMicroRecharge == allowAwakeMicroRecharge,
           loadedDayMaxHR == userGoals.maxHeartRateBpm,
           rawMetrics != nil,
           computedSummary != nil {
            return
        }

        loadDayTask?.cancel()
        loadDayTask = Task { [weak self] in
            guard let self else { return }
            await self.loadRawMetrics(force: force)
        }
    }

    func refreshCurrentTab() async {
        loadDayTask?.cancel()
        loadedDayKey = nil
        loadedHistoryAnchorKey = nil
        loadedHistoryDays = 0
        await loadRawMetrics(force: true)
        if selectedTab == .activity {
            loadedActivityKey = nil
            await loadActivityWorkouts(force: true)
        } else if selectedTab == .biology {
            await ensureHistoryLoaded(days: 180)
        }
    }

    func loadRawMetrics(force: Bool = false) async {
        let targetDate = selectedDate
        let targetDayKey = DayKey.string(for: targetDate, calendar: calendar)
        let targetMock = isMockMode
        let targetSleep = userGoals.sleepTargetMinutes
        let targetMicroRecharge = allowAwakeMicroRecharge
        let targetMaxHR = userGoals.maxHeartRateBpm
        let useDiskCache = shouldUseDiskCache
        let source = activeSource
        let cache = summaryCache
        let cal = calendar
        let now = Date()

        if !force,
           loadedDayKey == targetDayKey,
           loadedDayMockMode == targetMock,
           loadedDaySleepTarget == targetSleep,
           loadedDayMicroRecharge == targetMicroRecharge,
           loadedDayMaxHR == targetMaxHR,
           rawMetrics != nil,
           computedSummary != nil {
            return
        }

        isLoadingRawMetrics = true
        defer {
            if selectedDate == targetDate && isMockMode == targetMock {
                isLoadingRawMetrics = false
            }
        }

        let fetchedRaw = await source.fetchRawMetrics(for: targetDate)
        guard !Task.isCancelled else { return }
        guard selectedDate == targetDate && isMockMode == targetMock else { return }

        rawMetrics = fetchedRaw

        if cal.isDateInToday(targetDate), let steps = fetchedRaw.steps {
            stepsResult = StepsReadResult(
                steps: steps,
                startDate: cal.startOfDay(for: targetDate),
                endDate: fetchedRaw.fetchedAt,
                errorDescription: fetchedRaw.metricErrors["Passos"],
                sourceLabel: targetMock ? "Mock (dados sintéticos)" : "HealthKit (.cumulativeSum)"
            )
        }

        if useDiskCache && !force {
            let cachedSummary: ComputedDaySummary? = await Task.detached(priority: .userInitiated) {
                cache.loadComputedSummary(
                    for: targetDate,
                    isMock: targetMock,
                    referenceNow: now,
                    calendar: cal
                )
            }.value
            guard !Task.isCancelled else { return }
            guard selectedDate == targetDate && isMockMode == targetMock else { return }

            if let cachedSummary,
               cachedSummary.sleepScore.targetSleepMinutes == targetSleep,
               cachedSummary.bodyBattery.allowAwakeMicroRecharge == targetMicroRecharge {
                computedSummary = cachedSummary
                loadedDayKey = targetDayKey
                loadedDayMockMode = targetMock
                loadedDaySleepTarget = targetSleep
                loadedDayMicroRecharge = targetMicroRecharge
                loadedDayMaxHR = targetMaxHR
                publishWatchSnapshotIfEligible()
                await maybeOpenPendingLaunchHistory()
                return
            }
        }

        // Bateria Corporal v2 requer histórico de 60 dias para baselines 7d + 60d isolados
        let historyDays = 60
        let targetDayStart = cal.startOfDay(for: targetDate)
        let expectedKeys: [String] = stride(from: historyDays, through: 1, by: -1).compactMap { offset in
            guard let d = cal.date(byAdding: .day, value: -offset, to: targetDayStart) else {
                return nil
            }
            return DayKey.string(for: d, calendar: cal)
        }

        let cachedBaselines: [String: DailyBaselineSample]
        if useDiskCache && !force {
            cachedBaselines = await Task.detached(priority: .userInitiated) {
                cache.loadBaselineSamples(for: expectedKeys, isMock: targetMock)
            }.value
        } else {
            cachedBaselines = [:]
        }
        guard !Task.isCancelled else { return }
        guard selectedDate == targetDate && isMockMode == targetMock else { return }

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

            // Fase 3 RMSSD incremental: enriquece no máximo 3 noites recentes ainda não cacheadas
            // (jamais roda 60-90 queries pesadas de batimento-a-batimento na abertura do app).
            if !targetMock && !newlyFetched.isEmpty {
                let recentCandidates = newlyFetched
                    .filter { $0.totalSleepMinutes > 0 && $0.nightLnRMSSD == nil }
                    .sorted { $0.date > $1.date }
                    .prefix(3)

                for candidate in recentCandidates {
                    guard !Task.isCancelled else { return }
                    let prevDay = cal.date(byAdding: .day, value: -1, to: candidate.date)
                        ?? candidate.date.addingTimeInterval(-86_400)
                    let sleepWinStart = cal.date(bySettingHour: 21, minute: 0, second: 0, of: prevDay)
                        ?? candidate.date.addingTimeInterval(-3 * 3600)
                    let sleepWinEnd = cal.date(bySettingHour: 11, minute: 0, second: 0, of: candidate.date)
                        ?? candidate.date.addingTimeInterval(11 * 3600)

                    let rmssd = await source.fetchNightRMSSD(sleepStart: sleepWinStart, sleepEnd: sleepWinEnd)
                    if let lnRMSSD = rmssd.lnRMSSD {
                        let enriched = DailyBaselineSample(
                            dayKey: candidate.dayKey,
                            date: candidate.date,
                            totalSleepMinutes: candidate.totalSleepMinutes,
                            remMinutes: candidate.remMinutes,
                            deepMinutes: candidate.deepMinutes,
                            restingHeartRateBpm: candidate.restingHeartRateBpm,
                            sleepHeartRateAvgBpm: candidate.sleepHeartRateAvgBpm,
                            hrvSdnAvgMs: candidate.hrvSdnAvgMs,
                            respiratoryRateAvg: candidate.respiratoryRateAvg,
                            wristTemperatureCelsius: candidate.wristTemperatureCelsius,
                            activeEnergyKcal: candidate.activeEnergyKcal,
                            dailyTrainingLoad: candidate.dailyTrainingLoad,
                            steps: candidate.steps,
                            workoutMinutes: candidate.workoutMinutes,
                            workoutCount: candidate.workoutCount,
                            workoutActiveCaloriesKcal: candidate.workoutActiveCaloriesKcal,
                            bodyBatteryLeft: candidate.bodyBatteryLeft,
                            bodyBatteryCharged: candidate.bodyBatteryCharged,
                            bodyBatteryDrained: candidate.bodyBatteryDrained,
                            fatigueATL: candidate.fatigueATL,
                            stressAverage: candidate.stressAverage,
                            stressLowest: candidate.stressLowest,
                            stressHighest: candidate.stressHighest,
                            nightLnSDNN: candidate.nightLnSDNN,
                            nightLnRMSSD: lnRMSSD,
                            nightLowest30mHRBpm: candidate.nightLowest30mHRBpm,
                            sleepEfficiency: candidate.sleepEfficiency,
                            batteryEndOfDay: candidate.batteryEndOfDay,
                            bedtimeOffsetMinutes: candidate.bedtimeOffsetMinutes,
                            wakeHourLocal: candidate.wakeHourLocal,
                            oxygenSaturationPercent: candidate.oxygenSaturationPercent,
                            vo2MaxMlKgMin: candidate.vo2MaxMlKgMin,
                            leanBodyMassKg: candidate.leanBodyMassKg,
                            appleExerciseMinutes: candidate.appleExerciseMinutes,
                            strengthWorkoutMinutes: candidate.strengthWorkoutMinutes,
                            napMinutes: candidate.napMinutes,
                            sleepScore: candidate.sleepScore
                        )
                        mergedByKey[candidate.dayKey] = enriched
                        if let idx = newlyFetched.firstIndex(where: { $0.dayKey == candidate.dayKey }) {
                            newlyFetched[idx] = enriched
                        }
                    }
                }
            }

            fetchedCount = newlyFetched.count
            if useDiskCache && !newlyFetched.isEmpty {
                let toSave = newlyFetched
                await Task.detached(priority: .utility) {
                    cache.saveBaselineSamples(
                        toSave,
                        isMock: targetMock,
                        referenceNow: now,
                        calendar: cal
                    )
                }.value
            }
        }

        guard !Task.isCancelled else { return }
        guard selectedDate == targetDate && isMockMode == targetMock else { return }

        let orderedHistory = expectedKeys.compactMap { mergedByKey[$0] }
        if targetDayKey == todayDayKey {
            watchSyncHistorySamples = orderedHistory
        }
        let previousBattery: Int?
        if useDiskCache {
            previousBattery = await Task.detached(priority: .userInitiated) {
                cache.loadPreviousDayEndingBattery(
                    before: targetDate,
                    isMock: targetMock,
                    referenceNow: now,
                    calendar: cal
                )
            }.value
        } else {
            previousBattery = nil
        }
        guard !Task.isCancelled else { return }
        guard selectedDate == targetDate && isMockMode == targetMock else { return }

        let cachedCountSnapshot = cachedBaselines.count
        let fetchedCountSnapshot = fetchedCount
        let summary: ComputedDaySummary = await Task.detached(priority: .userInitiated) {
            BiometricPipeline.compute(
                rawMetrics: fetchedRaw,
                history: orderedHistory,
                previousDayEndingBattery: previousBattery,
                isMock: targetMock,
                targetSleepMinutes: targetSleep,
                allowAwakeMicroRecharge: targetMicroRecharge,
                userGoalsMaxHeartRateBpm: targetMaxHR,
                cachedHistoryDaysCount: cachedCountSnapshot,
                fetchedHistoryDaysCount: fetchedCountSnapshot,
                now: now,
                calendar: cal
            )
        }.value

        guard !Task.isCancelled else { return }
        guard selectedDate == targetDate && isMockMode == targetMock else { return }

        computedSummary = summary
        loadedDayKey = targetDayKey
        loadedDayMockMode = targetMock
        loadedDaySleepTarget = targetSleep
        loadedDayMicroRecharge = targetMicroRecharge
        loadedDayMaxHR = targetMaxHR

        if useDiskCache {
            let baselineSnapshot = makeBaselineSample(from: fetchedRaw, summary: summary)
            Task.detached(priority: .utility) {
                cache.saveComputedSummary(summary, referenceNow: now, calendar: cal)
                cache.saveBaselineSamples([baselineSnapshot], isMock: targetMock, referenceNow: now, calendar: cal)
            }
        }
        publishWatchSnapshotIfEligible()
        await maybeOpenPendingLaunchHistory()
    }

    // MARK: - Apple Watch Sync (Fase B1)

    /// Conecta o `PhoneWatchSyncManager` (singleton retido) a este estado. Chamado uma vez no `VitalPulseApp`.
    func connectWatchSync() {
        let manager = PhoneWatchSyncManager.shared
        manager.onRefreshRequested = { [weak self] in
            self?.handleWatchRefreshRequest()
        }
        manager.onCheckInReceived = { [weak self] payload in
            self?.applyWatchCheckIn(payload) ?? false
        }
        manager.activate()
    }

    /// Fase B2 — check-in vindo do Watch: merge não destrutivo no diário e republicação do snapshot.
    /// Vai sempre ao diário real (o Watch é real), exceto quando o app foi lançado com `-useMockData`.
    @discardableResult
    func applyWatchCheckIn(_ payload: WatchCheckInPayload) -> Bool {
        let store = launchedWithMockData ? mockJournalStore : realJournalStore
        guard store.applyWatchCheckIn(payload) else { return false }
        if store === activeJournalStore {
            journalLastModifiedAt = store.lastModifiedAt
            journalRevision += 1
        }
        PhoneWatchSyncManager.shared.publishJournalUpdate(
            dayKey: payload.dayKey,
            entry: store.entries[payload.dayKey]
        )
        return true
    }

    /// Dados reais sempre; mock apenas quando lançado com `-useMockData` (nunca sobrescreve o Watch com mock).
    private var canPublishToWatch: Bool {
        !isMockMode || launchedWithMockData
    }

    private var todayDayKey: String {
        DayKey.string(for: Date(), calendar: calendar)
    }

    private func publishWatchSnapshotIfEligible() {
        guard canPublishToWatch,
              let summary = computedSummary,
              summary.dayKey == todayDayKey,
              summary.isMock == isMockMode else {
            return
        }
        let manager = PhoneWatchSyncManager.shared
        // iPhone bloqueado / Saúde inacessível: nunca troca um snapshot bom do dia por um vazio.
        if !currentDayHasBiometricData,
           let last = manager.lastSnapshot,
           last.dayKey == summary.dayKey,
           last.hasBiometricData,
           last.isMock == summary.isMock {
            return
        }
        let historyForWatch: [DailyBaselineSample]
        if !watchSyncHistorySamples.isEmpty {
            historyForWatch = watchSyncHistorySamples
        } else if !historyBaselineSamples.isEmpty {
            historyForWatch = historyBaselineSamples
        } else {
            let dayStart = calendar.startOfDay(for: summary.date)
            let keys: [String] = stride(from: 60, through: 1, by: -1).compactMap { offset in
                guard let d = calendar.date(byAdding: .day, value: -offset, to: dayStart) else { return nil }
                return DayKey.string(for: d, calendar: calendar)
            }
            let cached = summaryCache.loadBaselineSamples(for: keys, isMock: summary.isMock)
            historyForWatch = keys.compactMap { cached[$0] }
            if !historyForWatch.isEmpty {
                watchSyncHistorySamples = historyForWatch
            }
        }
        manager.publishSnapshot(
            summary: summary,
            rawMetrics: rawMetrics,
            journalEntry: activeJournalStore.entry(for: summary.dayKey),
            hasBiometricData: currentDayHasBiometricData,
            themeAccentModeRaw: selectedTheme.rawValue,
            historySamples: historyForWatch,
            generatedAt: Date(),
            calendar: calendar
        )
    }

    private func publishWatchJournalIfEligible() {
        playEightBitSound(.confirm)
        guard canPublishToWatch else { return }
        let key = todayDayKey
        PhoneWatchSyncManager.shared.publishJournalUpdate(
            dayKey: key,
            entry: activeJournalStore.entry(for: key)
        )
    }

    /// Pedido "Sincronizar Agora" vindo do Watch: recalcula o dia atual se estiver defasado e republica.
    private func handleWatchRefreshRequest() {
        guard isToday else { return }
        guard let summary = computedSummary, summary.dayKey == todayDayKey else {
            triggerDayLoad(force: false)
            return
        }
        if Date().timeIntervalSince(summary.computedAt) > 5 * 60 {
            triggerDayLoad(force: true)
        } else {
            publishWatchSnapshotIfEligible()
        }
    }

    // MARK: - Universal History (7 / 30 / 90 days — Fase A7)

    func openHistory(for metric: HistoryMetricKind, inputs: [MetricInputItem] = []) {
        activeHistoryRequest = HistoryModalRequest(metric: metric, currentDayInputs: inputs)
        Task {
            await ensureHistoryLoaded(days: HistoryRange.days90.rawValue)
        }
    }

    func ensureHistoryLoaded(days: Int = HistoryRange.days90.rawValue) async {
        let targetDate = selectedDate
        let targetMock = isMockMode
        let useDiskCache = shouldUseDiskCache
        let cache = summaryCache
        let cal = calendar
        let anchorKey = "\(DayKey.string(for: targetDate, calendar: cal))-\(targetMock)-\(manualReloadNonce)"
        if loadedHistoryAnchorKey == anchorKey && loadedHistoryDays >= days && (!historyBaselineSamples.isEmpty || !useDiskCache) {
            return
        }

        isLoadingHistory = true
        defer { isLoadingHistory = false }

        let targetDayStart = cal.startOfDay(for: targetDate)
        let now = Date()
        let expectedKeys: [String] = stride(from: days, through: 1, by: -1).compactMap { offset in
            guard let d = cal.date(byAdding: .day, value: -offset, to: targetDayStart) else {
                return nil
            }
            return DayKey.string(for: d, calendar: cal)
        }

        let cachedBaselines: [String: DailyBaselineSample]
        if useDiskCache {
            cachedBaselines = await Task.detached(priority: .userInitiated) {
                cache.loadBaselineSamples(for: expectedKeys, isMock: targetMock)
            }.value
        } else {
            cachedBaselines = [:]
        }
        guard !Task.isCancelled else { return }
        guard selectedDate == targetDate && isMockMode == targetMock else { return }

        var mergedByKey = cachedBaselines

        if cachedBaselines.count < expectedKeys.count {
            let source = activeSource
            let fetched = await source.fetchBaselineHistory(endingAt: targetDayStart, days: days)
            guard !Task.isCancelled else { return }
            guard selectedDate == targetDate && isMockMode == targetMock else { return }

            var newlyFetched: [DailyBaselineSample] = []
            for sample in fetched {
                if mergedByKey[sample.dayKey] == nil {
                    mergedByKey[sample.dayKey] = sample
                    newlyFetched.append(sample)
                }
            }
            if useDiskCache && !newlyFetched.isEmpty {
                let toSave = newlyFetched
                await Task.detached(priority: .utility) {
                    cache.saveBaselineSamples(
                        toSave,
                        isMock: targetMock,
                        referenceNow: now,
                        calendar: cal
                    )
                }.value
            }
        }

        let cachedSummaries: [String: ComputedDaySummary]
        if useDiskCache {
            cachedSummaries = await Task.detached(priority: .userInitiated) {
                cache.loadComputedSummaries(for: expectedKeys, isMock: targetMock)
            }.value
        } else {
            cachedSummaries = [:]
        }
        guard !Task.isCancelled else { return }
        guard selectedDate == targetDate && isMockMode == targetMock else { return }

        historyBaselineSamples = expectedKeys.compactMap { mergedByKey[$0] }
        historyDailySummaries = cachedSummaries
        loadedHistoryAnchorKey = anchorKey
        loadedHistoryDays = days
        if DayKey.string(for: targetDate, calendar: cal) == todayDayKey {
            watchSyncHistorySamples = historyBaselineSamples
            publishWatchSnapshotIfEligible()
        }
    }

    func buildBiologicalAgeResult() -> BiologicalAgeResult {
        let baseHistory = historyBaselineSamples.isEmpty ? watchSyncHistorySamples : historyBaselineSamples
        return BiologicalAgeEngine.compute(
            rawMetrics: rawMetrics,
            summary: computedSummary,
            history: baseHistory,
            localProfile: localProfile,
            phenoAgeInput: phenoAgeLabInput,
            calendar: calendar
        )
    }

    func buildHistorySeries(
        for metric: HistoryMetricKind,
        range: HistoryRange
    ) -> MetricHistorySeries {
        _ = journalRevision
        var combinedHistory = historyBaselineSamples
        var combinedSummaries = historyDailySummaries

        if let summary = computedSummary {
            combinedSummaries[summary.dayKey] = summary
        }
        if let raw = rawMetrics {
            let currentSample = makeBaselineSample(from: raw, summary: computedSummary)
            combinedHistory.removeAll { $0.dayKey == currentSample.dayKey }
            combinedHistory.append(currentSample)
        }

        return HistoryEngine.buildSeries(
            metric: metric,
            range: range,
            referenceDate: selectedDate,
            baselineHistory: combinedHistory,
            dailySummaries: combinedSummaries,
            journalEntries: activeJournalStore.entries,
            goals: userGoals,
            baselines: computedSummary?.baselines,
            calendar: calendar
        )
    }

    func buildStressPatternSummary() -> StressPatternSummary {
        var combinedHistory = historyBaselineSamples
        var combinedSummaries = historyDailySummaries

        if let summary = computedSummary {
            combinedSummaries[summary.dayKey] = summary
        }
        if let raw = rawMetrics {
            let currentSample = makeBaselineSample(from: raw, summary: computedSummary)
            combinedHistory.removeAll { $0.dayKey == currentSample.dayKey }
            combinedHistory.append(currentSample)
        }

        return StressAnalyticsEngine.buildPatternSummary(
            range: selectedStressPatternRange,
            referenceDate: selectedDate,
            todayStress: computedSummary?.stress,
            baselineHistory: combinedHistory,
            dailySummaries: combinedSummaries,
            now: Date(),
            calendar: calendar
        )
    }

    private func makeBaselineSample(
        from raw: RawDayMetrics,
        summary: ComputedDaySummary?
    ) -> DailyBaselineSample {
        let dayStart = calendar.startOfDay(for: raw.date)
        let key = DayKey.string(for: dayStart, calendar: calendar)
        let workoutMins = Int((raw.workouts.reduce(0.0) { $0 + $1.durationSeconds } / 60.0).rounded())
        let strengthMins = Int(
            (raw.workouts
                .filter { $0.activityTypeCode == 50 || $0.activityTypeCode == 20 || $0.activityTypeCode == 59 }
                .reduce(0.0) { $0 + $1.durationSeconds } / 60.0).rounded()
        )
        let napMins = raw.naps.reduce(0) { $0 + $1.durationMinutes }
        let workoutKcalValues = raw.workouts.compactMap(\.activeEnergyKcal)
        let workoutActiveKcal: Double? = workoutKcalValues.isEmpty
            ? (raw.workouts.isEmpty ? 0.0 : nil)
            : workoutKcalValues.reduce(0.0, +)

        return DailyBaselineSample(
            dayKey: key,
            date: dayStart,
            totalSleepMinutes: raw.sleepSummary.totalAsleepMinutes,
            remMinutes: raw.sleepSummary.remMinutes,
            deepMinutes: raw.sleepSummary.deepMinutes,
            restingHeartRateBpm: raw.restingHeartRateBpm,
            sleepHeartRateAvgBpm: raw.sleepHeartRateAvgBpm,
            hrvSdnAvgMs: raw.hrvAverageMs,
            respiratoryRateAvg: raw.respiratoryRateSummary.avg,
            wristTemperatureCelsius: raw.wristTemperatureCelsius,
            activeEnergyKcal: raw.activeEnergyKcal,
            dailyTrainingLoad: summary?.fatigue.dailyLoad ?? 0.0,
            steps: raw.steps,
            workoutMinutes: workoutMins,
            workoutCount: raw.workouts.count,
            workoutActiveCaloriesKcal: workoutActiveKcal,
            bodyBatteryLeft: summary?.bodyBattery.left,
            bodyBatteryCharged: summary?.bodyBattery.charged,
            bodyBatteryDrained: summary?.bodyBattery.drained,
            fatigueATL: summary?.fatigue.atl7d,
            stressAverage: summary?.stress.average.map(Double.init),
            stressLowest: summary?.stress.lowest.map(Double.init),
            stressHighest: summary?.stress.highest.map(Double.init),
            nightLnSDNN: raw.nightRecovery?.nightLnSDNN,
            nightLnRMSSD: raw.nightRecovery?.nightLnRMSSD,
            nightLowest30mHRBpm: raw.nightRecovery?.nightLowest30mHRBpm,
            sleepEfficiency: raw.nightRecovery?.sleepEfficiency,
            batteryEndOfDay: summary?.bodyBattery.left,
            bedtimeOffsetMinutes: raw.sleepSummary.bedtimeStart.map {
                NightRecoveryMetrics.bedtimeOffsetMinutesFromMidnight($0, calendar: calendar)
            },
            wakeHourLocal: raw.sleepSummary.wakeTimeEnd.map {
                NightRecoveryMetrics.localHourDecimal($0, calendar: calendar)
            },
            oxygenSaturationPercent: raw.oxygenSaturationPercent,
            vo2MaxMlKgMin: raw.vo2MaxMlKgMin,
            leanBodyMassKg: raw.leanBodyMassKg,
            appleExerciseMinutes: raw.appleExerciseMinutes,
            strengthWorkoutMinutes: strengthMins > 0 ? strengthMins : nil,
            napMinutes: napMins > 0 ? napMins : nil,
            sleepScore: summary?.sleepScore.score
        )
    }

    // MARK: - Assistente de IA local (Fase A10)

    /// Junta tudo o que o assistente precisa ler: resumo do dia selecionado,
    /// prontidão, histórico de até 90 dias (do cache), diário, metas e treinos.
    func makeAssistantSnapshot() async -> AssistantDataSnapshot {
        await ensureHistoryLoaded(days: HistoryRange.days90.rawValue)

        var workouts = rawMetrics?.recentWorkouts ?? []
        workouts.append(contentsOf: rawMetrics?.workouts ?? [])
        workouts.append(contentsOf: activityWorkouts)

        let readiness = ReadinessEngine.buildBreakdown(
            summary: computedSummary,
            rawMetrics: rawMetrics,
            hasBiometricData: currentDayHasBiometricData
        )

        return AssistantDataSnapshot(
            referenceDate: selectedDate,
            isToday: isToday,
            isMock: isMockMode,
            todaySummary: currentDayHasBiometricData ? computedSummary : nil,
            todayRaw: rawMetrics,
            readiness: readiness.score == nil ? nil : readiness,
            history: historyBaselineSamples,
            journalEntries: activeJournalStore.entries,
            goals: userGoals,
            workouts: workouts,
            activityStatus: activityStatusRecord
        )
    }

    private func maybeOpenPendingLaunchHistory() async {
        if shouldAutoOpenActivityStatusSheet {
            shouldAutoOpenActivityStatusSheet = false
            isActivityStatusSheetPresented = true
            return
        }
        if shouldAutoOpenBatteryDetail {
            shouldAutoOpenBatteryDetail = false
            isBodyBatteryDetailPresented = true
            return
        }
        if shouldAutoOpenAIChat {
            shouldAutoOpenAIChat = false
            isAssistantSheetPresented = true
            return
        }
        if shouldAutoOpenDatePickerSheet {
            shouldAutoOpenDatePickerSheet = false
            isDatePickerSheetPresented = true
            return
        }
        if shouldAutoOpenReadinessSheet {
            shouldAutoOpenReadinessSheet = false
            isReadinessSheetPresented = true
            return
        }
        guard let metric = pendingLaunchHistoryMetric else { return }
        pendingLaunchHistoryMetric = nil
        let defaultInputs: [MetricInputItem]
        switch metric {
        case .sleepDuration:
            defaultInputs = computedSummary?.sleepScore.inputsBreakdown ?? []
        case .bodyBatteryLeft, .bodyBatteryCharged, .bodyBatteryDrained:
            defaultInputs = computedSummary?.bodyBattery.inputsBreakdown ?? []
        case .fatigueATL:
            defaultInputs = computedSummary?.fatigue.inputsBreakdown ?? []
        case .stressDailyAverage, .stressDailyPeak, .stressDailyLowest:
            defaultInputs = computedSummary?.stress.inputsBreakdown ?? []
        default:
            defaultInputs = []
        }
        activeHistoryRequest = HistoryModalRequest(metric: metric, currentDayInputs: defaultInputs)
        await ensureHistoryLoaded(days: HistoryRange.days90.rawValue)
    }

    // MARK: - Activity Tab & On-Demand Workout Detail (Fase A6)

    /// Abre o chat da IA pré-carregado com o resumo semanal do Coach.
    func openCoachChat(with seed: CoachChatSeed) {
        pendingCoachChatSeed = seed
        isAssistantSheetPresented = true
    }

    func consumeCoachChatSeed() -> CoachChatSeed? {
        defer { pendingCoachChatSeed = nil }
        return pendingCoachChatSeed
    }

    func loadActivityWorkouts(force: Bool = false) async {
        let targetPeriod = selectedActivityPeriod
        let targetMock = isMockMode
        let key = activityReloadKey
        if !force && loadedActivityKey == key && !activityWorkouts.isEmpty {
            return
        }
        let source = activeSource

        isLoadingActivityWorkouts = true
        defer { isLoadingActivityWorkouts = false }

        let fetched = await source.fetchWorkouts(for: targetPeriod, referenceDate: Date())
        guard !Task.isCancelled else { return }
        guard selectedActivityPeriod == targetPeriod && isMockMode == targetMock else { return }

        activityWorkouts = fetched
        loadedActivityKey = key

        if shouldAutoOpenFirstWorkoutDetail, let first = fetched.first {
            shouldAutoOpenFirstWorkoutDetail = false
            selectedWorkoutForDetail = first
            await loadWorkoutDetail(for: first)
        }
    }

    func loadWorkoutDetail(for workout: RawWorkoutSummary) async {
        let targetMock = isMockMode
        let targetMaxHR = userGoals.maxHeartRateBpm
        let loadedHistory = activityWorkouts
        let source = activeSource

        if activeWorkoutDetail?.summary.id != workout.id {
            activeWorkoutDetail = nil
        }
        isLoadingWorkoutDetail = true
        defer { isLoadingWorkoutDetail = false }

        let detail = await source.fetchWorkoutDetail(
            for: workout,
            allLoadedWorkouts: loadedHistory,
            maxHeartRateBpm: targetMaxHR
        )
        guard !Task.isCancelled else { return }
        guard isMockMode == targetMock else { return }

        activeWorkoutDetail = detail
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
        loadDayTask?.cancel()
        isMockMode.toggle()
        authResult = nil
        stepsResult = nil
        rawMetrics = nil
        computedSummary = nil
        activityWorkouts = []
        activeWorkoutDetail = nil
        selectedWorkoutForDetail = nil
        activeHistoryRequest = nil
        historyBaselineSamples = []
        historyDailySummaries = [:]
        watchSyncHistorySamples = []
        loadedHistoryAnchorKey = nil
        loadedHistoryDays = 0
        loadedDayKey = nil
        loadedDayMockMode = nil
        loadedActivityKey = nil
        userGoals = activeJournalStore.goals
        journalLastModifiedAt = activeJournalStore.lastModifiedAt
        journalRevision += 1
    }

    func clearAllCache() {
        loadDayTask?.cancel()
        summaryCache.clearAll()
        lastCacheClearDate = Date()
        computedSummary = nil
        historyBaselineSamples = []
        historyDailySummaries = [:]
        watchSyncHistorySamples = []
        loadedHistoryAnchorKey = nil
        loadedHistoryDays = 0
        loadedDayKey = nil
        loadedActivityKey = nil
        triggerManualReload()
    }

    func recordManualCheck() {
        persistenceSnapshot = persistence.recordManualCheck()
    }

    private static func parseStressMockZone(from arguments: [String]) -> StressMoodLevel? {
        guard let flagIndex = arguments.firstIndex(of: "-stressMockZone"),
              arguments.indices.contains(flagIndex + 1) else {
            return nil
        }
        return StressMoodLevel(rawValue: arguments[flagIndex + 1])
    }

    private static func parseInitialTab(from arguments: [String]) -> VitalTab? {
        guard let flagIndex = arguments.firstIndex(of: "-initialTab") else {
            return nil
        }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else { return nil }
        let raw = arguments[valueIndex].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch raw {
        case "home", "vitals":
            return .home
        case "biology", "bio":
            return .biology
        case "stress":
            return .stress
        case "activity":
            return .activity
        default:
            return VitalTab(rawValue: raw)
        }
    }

    private static func parseBiologySection(from arguments: [String]) -> (section: BiologySection, scrollToDrivers: Bool) {
        guard let flagIndex = arguments.firstIndex(of: "-biologySection") else {
            return (.biologicalAge, false)
        }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else { return (.biologicalAge, false) }
        switch arguments[valueIndex].trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "overview", "visao":
            return (.overview, false)
        case "drivers", "fatores":
            return (.biologicalAge, true)
        default:
            return (.biologicalAge, false)
        }
    }

    private static func parseOpenHistoryMetric(from arguments: [String]) -> HistoryMetricKind? {
        guard let flagIndex = arguments.firstIndex(of: "-openHistoryMetric") else {
            return nil
        }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else { return nil }
        return HistoryMetricKind.fromLaunchArgument(arguments[valueIndex])
    }

    private static func parseAppTheme(from arguments: [String]) -> AppThemeMode? {
        guard let flagIndex = arguments.firstIndex(of: "-appTheme") else {
            return nil
        }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else { return nil }
        return AppThemeMode.parse(from: arguments[valueIndex])
    }
}
