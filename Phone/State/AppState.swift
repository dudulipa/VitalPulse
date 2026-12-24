import Foundation
import Observation
import os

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

/// Tudo o que define o resultado de um dia: se um item muda, o cálculo guardado não vale mais.
struct DaySelection: Equatable, Sendable {
    let date: Date
    let isMock: Bool
    let sleepTargetMinutes: Int
    let allowAwakeMicroRecharge: Bool
    /// FC máx escolhida no Perfil, ou nil para estimar pela idade e pelos treinos.
    let customMaxHeartRateBpm: Int?
}

/// Leitura do Saúde e cálculo do mesmo dia. Entram na tela juntos, com as séries dos gráficos já prontas.
struct LoadedDay: Sendable {
    let selection: DaySelection
    let raw: RawDayMetrics
    let summary: ComputedDaySummary
    let sample: DailyBaselineSample
    let timelineSeries: TimelineSeriesData
    let stressSeries: StressSeriesData
    /// `false` = faltou ler algo (iPhone bloqueado, Saúde fora do ar): não vai para o disco e é refeito na próxima chance.
    let isReliable: Bool

    init(selection: DaySelection, raw: RawDayMetrics, summary: ComputedDaySummary, isReliable: Bool, calendar: Calendar) {
        self.selection = selection
        self.raw = raw
        self.summary = summary
        self.sample = DailyBaselineSample.make(from: raw, summary: summary, calendar: calendar)
        self.timelineSeries = ChartSeriesBuilder.buildTimeline(summary: summary, rawMetrics: raw, calendar: calendar)
        self.stressSeries = ChartSeriesBuilder.buildStress(stress: summary.stress, rawMetrics: raw, calendar: calendar)
        self.isReliable = isReliable
    }
}

/// Último resultado de uma conta pedida pelas telas: redesenhar (arrastar o dedo no gráfico, abrir um card) só refaz
/// a conta quando a entrada muda. Comparar entradas iguais é barato: arrays e dicionários iguais dividem a memória.
struct Memo<Input: Equatable, Output> {
    private var last: (input: Input, output: Output)?

    mutating func value(for input: Input, compute: (Input) -> Output) -> Output {
        if let last, last.input == input { return last.output }
        let output = compute(input)
        last = (input, output)
        return output
    }
}

@Observable
@MainActor
final class AppState {
    static let themeModeDefaultsKey = "vitalpulse.ui.themeMode"
    static let allowAwakeMicroRechargeDefaultsKey = "vitalpulse.battery.allowAwakeMicroRecharge"

    var selectedTab: VitalTab
    var selectedDate: Date
    var isMockMode: Bool
    var isProfileSheetPresented: Bool = false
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
    var selectedStressPatternRange: StressPatternRange = .days7
    var selectedActivityPeriod: ActivityPeriodFilter = .days7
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
                invalidateComputedDays()
            }
        }
    }

    var themePalette: ThemePalette {
        ThemePalette.forMode(selectedTheme)
    }

    private(set) var authResult: HealthAuthResult?
    private(set) var stepsResult: StepsReadResult?
    private var loadedDay: LoadedDay?
    /// Erro da última leitura do dia aberto. Fica à parte dos dados porque um refresh que falha não apaga os números bons.
    private(set) var dayReadErrorMessage: String?
    private(set) var persistenceSnapshot: PersistenceSnapshot
    private(set) var userGoals: UserGoals = .default
    private(set) var journalRevision: Int = 0
    /// O diário não pôde ser lido ou salvo (nil = tudo certo).
    private(set) var journalFileError: String?
    private(set) var isBusy: Bool = false
    private(set) var isLoadingRawMetrics: Bool = false
    private(set) var manualReloadNonce: Int = 0
    private(set) var lastCacheClearDate: Date?
    private(set) var activityWorkouts: [RawWorkoutSummary] = [] {
        didSet { activityTotals = WorkoutTotals(activityWorkouts) }
    }
    private(set) var activityTotals = WorkoutTotals([])
    /// Período a que `activityWorkouts` pertence: enquanto outro período carrega, os totais seguem com o rótulo certo.
    private(set) var activityWorkoutsPeriod: ActivityPeriodFilter = .days7
    private(set) var activityWorkoutsError: String?
    private(set) var activeWorkoutDetail: WorkoutDetailData?
    private(set) var historyBaselineSamples: [DailyBaselineSample] = []
    private var historyDailySummaries: [String: ComputedDaySummary] = [:]
    // Contadores, não Bool: uma carga cancelada termina depois que a seguinte começou e apagaria o indicador dela.
    private var activityLoadsInFlight = 0
    private var historyLoadsInFlight = 0
    var isLoadingActivityWorkouts: Bool { activityLoadsInFlight > 0 }
    var isLoadingHistory: Bool { historyLoadsInFlight > 0 }

    /// `true` somente quando o processo foi lançado com `-useMockData` (CI/screenshots).
    /// Alternar para Mock dentro do app nunca publica dados sintéticos no Apple Watch.
    private let launchedWithMockData: Bool
    private var shouldAutoOpenFirstWorkoutDetail: Bool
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
    private let mockSource: any HealthDataSource
    private let mockScenario: MockDataScenario
    private let summaryCache: DailySummaryCache
    private let realJournalStore: JournalStore
    /// Só existe quando o modo de demonstração é usado.
    @ObservationIgnored private lazy var mockJournalStore: JournalStore = mockScenario == .empty
        ? JournalStore(
            baseURL: FileManager.default.temporaryDirectory
                .appendingPathComponent("VitalPulseMockEmptyJournal-\(UUID().uuidString)", isDirectory: true)
        )
        : JournalStore.makeMockDemoStore(for: Date(), calendar: calendar)
    private let defaults: UserDefaults
    private let calendar: Calendar

    private(set) var loadDayTask: Task<Void, Never>?
    /// Incrementa a cada carga real: só a mais recente desliga o indicador de carregamento.
    private var dayLoadGeneration = 0
    /// Carga em andamento (chave + início): uma carga equivalente recente não é cancelada/reiniciada.
    private var inFlightDayLoad: (key: String, startedAt: Date)?
    /// Início do dia "Hoje" na última verificação: detecta a virada do dia com o app aberto em Hoje.
    private var todayAnchor: Date
    private var isSceneActive = false
    private var stopHeartObservers: (() -> Void)?
    private var observerRefreshTask: Task<Void, Never>?
    private var rmssdBackfillTask: Task<Void, Never>?
    /// Noites cujo RMSSD já foi procurado nesta sessão (sem série batimento a batimento, não adianta repetir).
    private var rmssdCheckedNights: Set<String> = []
    private var loadedActivityKey: String?
    private var loadedActivityAt = Date.distantPast
    private var requestedWorkoutDetailID: UUID?

    @ObservationIgnored private var biologyMemo = Memo<BiologyInputs, BiologicalAgeResult>()
    @ObservationIgnored private var biologyTrendMemo = Memo<BiologyInputs, [BiologyTrendPoint]>()
    @ObservationIgnored private var historyMemo = Memo<HistoryInputs, MetricHistorySeries>()
    @ObservationIgnored private var stressPatternMemo = Memo<StressPatternInputs, StressPatternSummary>()

    init(
        persistence: AppPersistence,
        summaryCache: DailySummaryCache = DailySummaryCache(),
        journalStore: JournalStore = JournalStore(deferLoad: true),
        defaults: UserDefaults = .standard,
        arguments: [String] = ProcessInfo.processInfo.arguments,
        calendar: Calendar = .current,
        mockDataSource: (any HealthDataSource)? = nil
    ) {
        let mockEnabled = arguments.contains("-useMockData")
        let parsedScenario = mockEnabled ? MockDataScenario.parse(from: arguments) : .normal

        self.persistence = persistence
        self.healthKitSource = HealthKitDataSource()
        self.mockScenario = parsedScenario
        self.mockSource = mockDataSource ?? MockDataSource(scenario: parsedScenario)
        self.summaryCache = summaryCache
        self.realJournalStore = journalStore
        self.defaults = defaults
        self.calendar = calendar

        let today = calendar.startOfDay(for: Date())
        self.selectedDate = today
        self.todayAnchor = today
        self.isMockMode = mockEnabled
        self.launchedWithMockData = mockEnabled
        self.selectedTab = Self.parseInitialTab(from: arguments) ?? .home
        self.shouldAutoOpenFirstWorkoutDetail = arguments.contains("-openFirstWorkoutDetail")
        self.shouldAutoOpenActivityStatusSheet = arguments.contains("-openActivityStatusSheet")
        self.shouldAutoOpenBatteryDetail = arguments.contains("-openBatteryDetail")
        self.shouldAutoOpenAIChat = arguments.contains("-openAIChat")
        self.shouldAutoOpenDatePickerSheet = arguments.contains("-openDatePickerSheet")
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

        ChiptuneSoundEngine.shared.isEnabled = initialEightBitSound

        summaryCache.onFileError = { AppLog.storage.error("\($0, privacy: .public)") }
        journalStore.onFileStatus = { [weak self] error in
            if let error { AppLog.storage.error("\(error, privacy: .public)") }
            Task { @MainActor in self?.updateJournalFileError(error) }
        }
        syncJournalState()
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

    private var currentSelection: DaySelection {
        DaySelection(
            date: selectedDate,
            isMock: isMockMode,
            sleepTargetMinutes: userGoals.sleepTargetMinutes,
            allowAwakeMicroRecharge: allowAwakeMicroRecharge,
            customMaxHeartRateBpm: userGoals.customMaxHeartRateBpm
        )
    }

    /// Só vale para o dia escolhido: ao trocar de dia (ou na virada da meia-noite) as telas mostram "carregando",
    /// nunca os números de um dia com o rótulo de outro.
    private var visibleDay: LoadedDay? {
        guard let loadedDay, loadedDay.selection.date == selectedDate, loadedDay.selection.isMock == isMockMode else {
            return nil
        }
        return loadedDay
    }

    var rawMetrics: RawDayMetrics? { visibleDay?.raw }
    var computedSummary: ComputedDaySummary? { visibleDay?.summary }
    var timelineSeries: TimelineSeriesData? { visibleDay?.timelineSeries }
    var stressSeries: StressSeriesData? { visibleDay?.stressSeries }

    /// FC máxima que os motores usam: a escolhida no Perfil ou a estimada pela idade e pelos treinos.
    var effectiveMaxHeartRateBpm: Int {
        (rawMetrics?.biometricProfile ?? .default)
            .effectiveMaxHeartRate(userGoalsMaxHeartRateBpm: userGoals.customMaxHeartRateBpm)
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

    /// Leitura que manda na tela Stress; `-stressMockZone` (só com `-useMockData`) força a zona nas capturas.
    var heroStressReading: (classification: StressZoneClassification, date: Date?)? {
        guard let stress = computedSummary?.stress else { return nil }
        let latest = StressAnalyticsEngine.latestMeasurement(from: stress)
        let score = stressMockZoneOverride?.mockRepresentativeScore ?? latest?.score ?? stress.current
        return StressAnalyticsEngine.classify(score: score).map { ($0, latest?.date) }
    }

    var formattedHeaderDayLabel: String {
        if calendar.isDateInToday(selectedDate) {
            return "Hoje"
        }
        if calendar.isDateInYesterday(selectedDate) {
            return "Ontem"
        }
        return DateFormat.weekday.string(from: selectedDate).capitalized
    }

    var formattedHeaderDayMonth: String {
        DateFormat.dayMonth.string(from: selectedDate)
    }

    var formattedFullLongDate: String {
        DateFormat.longDate.string(from: selectedDate)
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
        "\(Int(selectedDate.timeIntervalSince1970))-\(isMockMode)-\(userGoals.sleepTargetMinutes)-\(userGoals.customMaxHeartRateBpm ?? 0)-\(allowAwakeMicroRecharge)-\(manualReloadNonce)"
    }

    var activityReloadKey: String {
        "\(selectedActivityPeriod.rawValue)-\(isMockMode)-\(manualReloadNonce)"
    }

    var isToday: Bool {
        calendar.isDateInToday(selectedDate)
    }

    var formattedSelectedDate: String {
        if calendar.isDateInToday(selectedDate) {
            return "Hoje"
        }
        if calendar.isDateInYesterday(selectedDate) {
            return "Ontem"
        }
        return DateFormat.dayMonth.string(from: selectedDate)
    }

    func goToPreviousDay() {
        selectedDate = calendar.startOfDay(for: calendar.addingDays(-1, to: selectedDate))
    }

    func goToNextDay() {
        guard !isToday else { return }
        let next = calendar.startOfDay(for: calendar.addingDays(1, to: selectedDate))
        selectedDate = min(next, calendar.startOfDay(for: Date()))
    }

    func triggerManualReload() {
        manualReloadNonce += 1
    }

    // MARK: - Journal & Goals Actions

    /// Traz para a tela o que está no diário ativo (metas e registros).
    private func syncJournalState() {
        let goals = activeJournalStore.goals
        if userGoals != goals { userGoals = goals }
        journalRevision += 1
    }

    private func updateJournalFileError(_ error: String?) {
        if journalFileError != error { journalFileError = error }
    }

    /// As metas entram na conta do dia: sem o diário lido, o cálculo sairia com as metas padrão.
    private func loadJournalIfNeeded() async {
        let store = activeJournalStore
        guard !store.isLoaded else { return }
        await store.loadInBackground()
        syncJournalState()
        if store.isLoaded { PhoneWatchSyncManager.shared.retryBufferedCheckIns() }
    }

    /// Uma preferência que entra na conta mudou: os dias guardados foram feitos com a antiga.
    private func invalidateComputedDays() {
        cancelDayLoad()
        summaryCache.clearAll()
        loadedDay = nil
        // Muda o `reloadKey`, e a tela pede a carga de novo.
        triggerManualReload()
    }

    func updateGoals(_ newGoals: UserGoals) {
        let previous = currentSelection
        activeJournalStore.updateGoals(newGoals)
        syncJournalState()
        if currentSelection != previous { invalidateComputedDays() }
    }

    func toggleJournalTag(_ tagID: String) {
        activeJournalStore.toggleTag(tagID, for: selectedDayKey)
        syncJournalState()
        publishWatchJournalIfEligible()
    }

    func updateJournalNote(_ note: String) {
        guard activeJournalStore.entry(for: selectedDayKey).note != note else { return }
        activeJournalStore.updateNote(note, for: selectedDayKey)
        syncJournalState()
    }

    /// Tocar na nota já escolhida desmarca.
    private static func toggled(_ current: Int?, _ tapped: Int?) -> Int? {
        current == tapped ? nil : tapped
    }

    func updateMorningFeeling(_ score: Int?) {
        let current = activeJournalStore.entry(for: selectedDayKey).morningFeelingScore
        activeJournalStore.updateMorningFeeling(Self.toggled(current, score), for: selectedDayKey)
        syncJournalState()
    }

    func updateEveningFeeling(_ score: Int?) {
        let current = activeJournalStore.entry(for: selectedDayKey).eveningFeelingScore
        activeJournalStore.updateEveningFeeling(Self.toggled(current, score), for: selectedDayKey)
        syncJournalState()
    }

    func updateHooperField(
        fatigue: Int? = nil,
        stress: Int? = nil,
        soreness: Int? = nil,
        sleepQuality: Int? = nil
    ) {
        var hooper = activeJournalStore.entry(for: selectedDayKey).hooperCheckIn ?? HooperCheckIn()
        if let fatigue { hooper.fatigue = Self.toggled(hooper.fatigue, fatigue) }
        if let stress { hooper.stress = Self.toggled(hooper.stress, stress) }
        if let soreness { hooper.soreness = Self.toggled(hooper.soreness, soreness) }
        if let sleepQuality { hooper.sleepQuality = Self.toggled(hooper.sleepQuality, sleepQuality) }
        activeJournalStore.updateHooperCheckIn(hooper, for: selectedDayKey)
        syncJournalState()
        publishWatchJournalIfEligible()
    }

    func exportJournalJSONData() throws -> Data {
        try activeJournalStore.exportJSONData()
    }

    func importJournalJSONData(
        _ data: Data,
        strategy: JournalImportStrategy
    ) throws -> JournalImportReport {
        let previous = currentSelection
        let report = try activeJournalStore.importJSONData(data, strategy: strategy)
        syncJournalState()
        publishWatchJournalIfEligible()
        if currentSelection != previous { invalidateComputedDays() }
        return report
    }

    // MARK: - HealthKit & Pipeline Loading (with Task Cancellation & Off-Main-Thread Cache I/O)

    /// Hoje é sempre volátil: o resultado em memória vale no máximo isto (foreground, troca de aba, Watch).
    nonisolated static let todayTTL: TimeInterval = 75
    /// Rajadas de amostras de FC/VFC do Watch viram um único recálculo.
    nonisolated static let heartObserverDebounce: Duration = .milliseconds(2500)
    /// Amostra nova logo após um cálculo de Hoje espera o próximo aviso (ou o TTL) em vez de refazer tudo.
    nonisolated static let heartObserverMinInterval: TimeInterval = 20
    /// Dias anteriores que formam as baselines (7 e 60 dias) da Bateria, do Stress e do Monitor de Saúde.
    private static let baselineHistoryDays = 60

    /// Ponto único de recarga automática do dia selecionado (puxar para atualizar usa `refreshCurrentTab`).
    /// - `maxAge`: idade máxima aceitável do resultado de Hoje em memória (0 = recalcular agora).
    func triggerDayLoad(maxAge: TimeInterval = AppState.todayTTL) {
        let key = reloadKey
        if hasFreshLoadedDay(maxAge: maxAge) {
            // Uma carga de outro dia/modo que ainda roda ficou obsoleta.
            if inFlightDayLoad?.key != key { cancelDayLoad() }
            return
        }
        // Carga equivalente já começou dentro de `maxAge` (ex.: .task + scenePhase no boot): não reinicia.
        if let inFlight = inFlightDayLoad, inFlight.key == key,
           Date().timeIntervalSince(inFlight.startedAt) < maxAge {
            return
        }

        cancelDayLoad()
        loadDayTask = Task { [weak self] in
            guard let self else { return }
            await self.loadRawMetrics(maxAge: maxAge)
        }
    }

    /// Esquece também a "carga em andamento": senão, voltar ao dia da carga cancelada não começaria outra.
    private func cancelDayLoad() {
        loadDayTask?.cancel()
        inFlightDayLoad = nil
    }

    /// Resultado em memória reaproveitável para a seleção atual. Leitura incompleta nunca é "fresca".
    func hasFreshLoadedDay(maxAge: TimeInterval, now: Date = Date()) -> Bool {
        guard let loadedDay, loadedDay.isReliable, loadedDay.selection == currentSelection else { return false }
        return !calendar.isDate(selectedDate, inSameDayAs: now)
            || now.timeIntervalSince(loadedDay.summary.computedAt) < maxAge
    }

    // MARK: - Coordenador de atualização automática de Hoje

    /// App voltou ao primeiro plano: vira o dia se preciso, recalcula Hoje se defasado e observa o Saúde.
    func sceneDidBecomeActive() {
        isSceneActive = true
        handleDayChange()
        triggerDayLoad()
        updateHeartObservers()
        // A lista de treinos só recarrega ao entrar na aba; quem voltou ao app já nela também quer o treino novo.
        if selectedTab == .activity {
            Task { await loadActivityWorkouts() }
        }
    }

    func sceneDidLeaveActive() {
        isSceneActive = false
        updateHeartObservers()
        PhoneWatchSyncManager.shared.pushPendingContext()
    }

    /// Troca de aba: Home/Biology/Stress/Activity leem o mesmo resumo; Hoje defasado é recalculado uma vez.
    func tabDidChange() {
        triggerDayLoad()
    }

    /// Virada do dia (meia-noite, fuso, volta do background num dia novo). Quem estava em "Hoje" segue em Hoje;
    /// a nova data muda o `reloadKey` e recarrega com o carry-over de ontem.
    func handleDayChange(now: Date = Date()) {
        let today = calendar.startOfDay(for: now)
        guard today != todayAnchor else { return }
        if calendar.isDate(selectedDate, inSameDayAs: todayAnchor) {
            selectedDate = today
        }
        todayAnchor = today
    }

    /// FC/VFC novas recalculam Hoje sozinhas — só com o app ativo (nunca entrega em segundo plano).
    private func updateHeartObservers() {
        let shouldObserve = isSceneActive && !isMockMode && authResult?.requestSucceeded == true
        guard shouldObserve != (stopHeartObservers != nil) else { return }
        if shouldObserve {
            stopHeartObservers = healthKitSource.observeHeartSamples { [weak self] in
                Task { @MainActor in self?.scheduleObserverRefresh() }
            }
        } else {
            stopHeartObservers?()
            stopHeartObservers = nil
            observerRefreshTask?.cancel()
        }
    }

    private func scheduleObserverRefresh() {
        observerRefreshTask?.cancel()
        observerRefreshTask = Task { [weak self] in
            do {
                try await Task.sleep(for: Self.heartObserverDebounce)
            } catch {
                return // nova amostra reiniciou a janela de debounce
            }
            // Já calculando (guard "isRefreshingToday") ou recém-calculado — inclusive o aviso inicial que o
            // HealthKit manda ao registrar o observer: não refaz o dia em duplicidade.
            guard let self, self.isSceneActive, self.isToday, !self.isLoadingRawMetrics else { return }
            AppLog.stress.debug("Novas amostras de FC/VFC: recalculando Hoje")
            self.triggerDayLoad(maxAge: Self.heartObserverMinInterval)
        }
    }

    func refreshCurrentTab() async {
        cancelDayLoad()
        await loadRawMetrics(force: true)
        if loadedHistoryDays > 0 {
            let days = loadedHistoryDays
            loadedHistoryAnchorKey = nil
            loadedHistoryDays = 0
            await ensureHistoryLoaded(days: days)
        }
        if selectedTab == .activity {
            await loadActivityWorkouts(force: true)
        }
    }

    private func isCurrent(_ selection: DaySelection) -> Bool {
        !Task.isCancelled && selection == currentSelection
    }

    /// - `force`: busca tudo de novo no Saúde, sem aceitar o dia nem o histórico guardados.
    func loadRawMetrics(force: Bool = false, maxAge: TimeInterval = AppState.todayTTL) async {
        await loadJournalIfNeeded()
        guard !Task.isCancelled else { return }

        let selection = currentSelection
        let now = Date()
        if !force && hasFreshLoadedDay(maxAge: maxAge, now: now) {
            return
        }

        let loadStartedAt = ContinuousClock.now
        dayLoadGeneration += 1
        let generation = dayLoadGeneration
        inFlightDayLoad = (reloadKey, now)
        isLoadingRawMetrics = true
        rmssdBackfillTask?.cancel()
        defer {
            // Só a carga mais recente encerra o indicador (antes, D-1 cancelado ao voltar para Hoje o deixava preso).
            if generation == dayLoadGeneration {
                isLoadingRawMetrics = false
                inFlightDayLoad = nil
            }
        }

        let source = activeSource
        let cache: DailySummaryCache? = shouldUseDiskCache ? summaryCache : nil
        let cal = calendar

        // Sem a permissão pedida, toda query falha com "autorização não determinada" e o dia sai vazio.
        // Se o usuário já respondeu, o iOS devolve na hora sem mostrar nada.
        if !selection.isMock && authResult?.requestSucceeded != true {
            authResult = await source.requestAuthorization()
            updateHeartObservers()
            guard isCurrent(selection) else { return }
        }

        // O dia e o contexto dele (60 dias + véspera) não dependem um do outro: correm em paralelo.
        async let dayRead = source.fetchRawMetrics(for: selection.date)

        var storedSummary: ComputedDaySummary?
        if let cache, !force {
            storedSummary = await Task.detached(priority: .userInitiated) {
                cache.loadComputedSummary(for: selection.date, isMock: selection.isMock, referenceNow: now, calendar: cal)
            }.value
            if storedSummary?.sleepScore.targetSleepMinutes != selection.sleepTargetMinutes
                || storedSummary?.bodyBattery.allowAwakeMicroRecharge != selection.allowAwakeMicroRecharge {
                storedSummary = nil
            }
        }
        var context: DayContext?
        if storedSummary == nil {
            context = await loadDayContext(selection, source: source, cache: cache, force: force, now: now)
        }
        let raw = await dayRead
        guard isCurrent(selection) else { return }

        let isReliable = !raw.hasCoreDataAccessErrors && context?.carryOver.isReliable != false
        let day = await Task.detached(priority: .userInitiated) { [storedSummary, context] in
            let summary = storedSummary ?? BiometricPipeline.compute(
                rawMetrics: raw,
                history: context?.history ?? [],
                previousDayEndingBattery: context?.carryOver.endingLevel,
                isMock: selection.isMock,
                targetSleepMinutes: selection.sleepTargetMinutes,
                allowAwakeMicroRecharge: selection.allowAwakeMicroRecharge,
                userGoalsMaxHeartRateBpm: selection.customMaxHeartRateBpm,
                cachedHistoryDaysCount: context?.cachedDays ?? 0,
                fetchedHistoryDaysCount: context?.fetchedDays ?? 0,
                now: now,
                calendar: cal
            )
            return LoadedDay(selection: selection, raw: raw, summary: summary, isReliable: isReliable, calendar: cal)
        }.value
        guard isCurrent(selection) else { return }

        publish(day, history: context?.history)

        // Leitura incompleta aparece na tela, mas nunca vira cache de dia fechado.
        if let cache, isReliable, let context {
            cache.saveComputedSummary(day.summary, referenceNow: now, calendar: cal)
            cache.saveBaselineSamples([day.sample], isMock: selection.isMock, referenceNow: now, calendar: cal)
            if !selection.isMock {
                backfillNightRMSSD(in: context.history, source: source, cache: cache)
            }
        }
        AppLog.performance.debug(
            "Dia \(day.summary.dayKey, privacy: .private) pronto em \(String(describing: ContinuousClock.now - loadStartedAt), privacy: .public) (\(context?.fetchedDays ?? 0) dias de histórico buscados)"
        )
        await maybeOpenPendingLaunchHistory()
    }

    /// Troca o dia da tela de uma vez (leitura, cálculo e gráficos) e avisa o Watch.
    private func publish(_ day: LoadedDay, history: [DailyBaselineSample]?) {
        if day.raw.hasCoreDataAccessErrors {
            let failing = day.raw.metricErrors.keys.sorted().joined(separator: ", ")
            AppLog.healthKit.error("Leitura degradada de \(day.summary.dayKey, privacy: .private): \(failing, privacy: .public)")
        }
        dayReadErrorMessage = day.raw.metricErrors.values.sorted().first

        // Refresh que falhou (ex.: iPhone bloqueado) não troca números bons por uma tela vazia: só o aviso aparece.
        if !day.isReliable, let shown = visibleDay, shown.isReliable, shown.selection == day.selection { return }

        loadedDay = day
        if day.summary.dayKey == todayDayKey {
            if let history { watchSyncHistorySamples = history }
            if let steps = day.raw.steps {
                stepsResult = StepsReadResult(
                    steps: steps,
                    startDate: day.selection.date,
                    endDate: day.raw.fetchedAt,
                    errorDescription: day.raw.metricErrors["Passos"],
                    sourceLabel: day.selection.isMock ? "Mock (dados sintéticos)" : "HealthKit (.cumulativeSum)"
                )
            }
        }
        publishWatchSnapshotIfEligible()
    }

    /// Chaves dos `count` dias anteriores a `dayStart`, do mais antigo ao mais recente.
    private func previousDayKeys(_ count: Int, before dayStart: Date) -> [String] {
        stride(from: count, through: 1, by: -1).map {
            DayKey.string(for: calendar.addingDays(-$0, to: dayStart), calendar: calendar)
        }
    }

    private struct DayContext: Sendable {
        let history: [DailyBaselineSample]
        let cachedDays: Int
        let fetchedDays: Int
        let carryOver: BatteryCarryOverResolver.Resolution
    }

    /// Os 60 dias anteriores e a Bateria com que a véspera terminou, sempre pelo motor completo.
    private func loadDayContext(
        _ selection: DaySelection,
        source: any HealthDataSource,
        cache: DailySummaryCache?,
        force: Bool,
        now: Date
    ) async -> DayContext {
        let dayStart = calendar.startOfDay(for: selection.date)
        let expectedKeys = previousDayKeys(Self.baselineHistoryDays, before: dayStart)
        // Ontem e o dia de aquecimento são refeitos (e gravados) pelo resolver logo abaixo: faltar só eles não
        // exige rebuscar 60 dias, e a versão resumida da busca em lote não pode ir para o disco no lugar deles.
        let warmUpKeys = Set(expectedKeys.suffix(BatteryCarryOverResolver.warmUpDays))

        var byKey: [String: DailyBaselineSample] = [:]
        if let cache {
            byKey = await Task.detached(priority: .userInitiated) {
                cache.loadBaselineSamples(for: expectedKeys, isMock: selection.isMock)
            }.value
        }
        let cachedDays = byKey.count

        var fetched: [DailyBaselineSample] = []
        let needsFetch = force || expectedKeys.contains { byKey[$0] == nil && !warmUpKeys.contains($0) }
        if needsFetch {
            fetched = await source.fetchBaselineHistory(endingAt: dayStart, days: Self.baselineHistoryDays)
            let updated = fetched
                .filter { force || byKey[$0.dayKey] == nil }
                .map { $0.fillingComputedGaps(from: byKey[$0.dayKey]) }
            for sample in updated { byKey[sample.dayKey] = sample }
            if !Task.isCancelled {
                cache?.saveBaselineSamples(
                    updated.filter { !warmUpKeys.contains($0.dayKey) },
                    isMock: selection.isMock,
                    referenceNow: now,
                    calendar: calendar
                )
            }
        }

        let carryOver = await BatteryCarryOverResolver(
            source: source,
            cache: cache,
            isMock: selection.isMock,
            targetSleepMinutes: selection.sleepTargetMinutes,
            allowAwakeMicroRecharge: selection.allowAwakeMicroRecharge,
            userGoalsMaxHeartRateBpm: selection.customMaxHeartRateBpm,
            now: now,
            calendar: calendar,
            // Lista vazia é falha de leitura: a fonte devolve um registro por dia, mesmo sem dados.
            historyIsComplete: !needsFetch || !fetched.isEmpty
        ).resolve(before: dayStart, history: byKey)
        for sample in carryOver.recomputedSamples {
            byKey[sample.dayKey] = sample
        }
        if !carryOver.isReliable, !Task.isCancelled {
            AppLog.battery.notice("Véspera ou histórico ilegível: o dia aparece, mas não vai para o cache")
        }

        return DayContext(
            history: expectedKeys.compactMap { byKey[$0] },
            cachedDays: cachedDays,
            fetchedDays: fetched.count,
            carryOver: carryOver
        )
    }

    /// Completa o RMSSD das noites antigas aos poucos (até 3 por carga, com a tela já pronta): sem isso a baseline de
    /// VFC batimento a batimento só amadureceria abrindo dia por dia, e 60 noites de uma vez são consultas demais.
    private func backfillNightRMSSD(
        in history: [DailyBaselineSample],
        source: any HealthDataSource,
        cache: DailySummaryCache
    ) {
        let pending = history
            .filter { $0.nightLnRMSSD == nil && $0.nightLnSDNN != nil && !rmssdCheckedNights.contains($0.dayKey) }
            .suffix(3)
        guard !pending.isEmpty else { return }
        let cal = calendar
        rmssdBackfillTask = Task { [weak self] in
            for sample in pending.reversed() {
                let (start, end) = Self.nightRMSSDWindow(for: sample, calendar: cal)
                let night = await source.fetchNightRMSSD(sleepStart: start, sleepEnd: end)
                guard !Task.isCancelled else { return }
                self?.rmssdCheckedNights.insert(sample.dayKey)
                guard let lnRMSSD = night.lnRMSSD else { continue }
                var enriched = sample
                enriched.nightLnRMSSD = lnRMSSD
                cache.saveBaselineSamples([enriched], isMock: false, calendar: cal)
            }
        }
    }

    /// Janela da noite para o RMSSD: o sono real gravado (30 min de folga em cada ponta) quando existe;
    /// só sem horário de dormir/acordar usa a janela fixa 21:00–11:00, que corta quem dorme tarde ou acorda depois das 11h.
    nonisolated static func nightRMSSDWindow(for sample: DailyBaselineSample, calendar cal: Calendar) -> (Date, Date) {
        let dayStart = cal.startOfDay(for: sample.date)
        if let bedOffset = sample.bedtimeOffsetMinutes, let wakeHour = sample.wakeHourLocal {
            let start = dayStart.addingTimeInterval((bedOffset - 30) * 60)
            let end = dayStart.addingTimeInterval((wakeHour * 60 + 30) * 60)
            if end > start { return (start, end) }
        }
        let start = cal.date(bySettingHour: 21, minute: 0, second: 0, of: cal.addingDays(-1, to: dayStart))
            ?? dayStart.addingTimeInterval(-3 * 3600)
        let end = cal.date(bySettingHour: 11, minute: 0, second: 0, of: dayStart) ?? dayStart.addingTimeInterval(11 * 3600)
        return (start, end)
    }

    // MARK: - Apple Watch Sync (Fase B1)

    /// Conecta o `PhoneWatchSyncManager` (singleton retido) a este estado. Chamado uma vez no `VitalPulseApp`.
    func connectWatchSync() {
        let manager = PhoneWatchSyncManager.shared
        manager.onRefreshRequested = { [weak self] in
            self?.handleWatchRefreshRequest()
        }
        manager.onCheckInReceived = { [weak self] payload in
            self?.applyWatchCheckIn(payload) ?? .journalUnavailable
        }
        manager.activate()
    }

    /// Fase B2 — check-in vindo do Watch: merge não destrutivo no diário e republicação do snapshot.
    /// Vai sempre ao diário real (o Watch é real), exceto quando o app foi lançado com `-useMockData`.
    private func applyWatchCheckIn(_ payload: WatchCheckInPayload) -> WatchCheckInOutcome {
        let store = launchedWithMockData ? mockJournalStore : realJournalStore
        guard store.applyWatchCheckIn(payload) else {
            return store.isLoaded ? .ignoredOlder : .journalUnavailable
        }
        if store === activeJournalStore { syncJournalState() }
        PhoneWatchSyncManager.shared.publishJournalUpdate(
            dayKey: payload.dayKey,
            entry: store.entries[payload.dayKey]
        )
        return .applied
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
           let last = manager.currentSnapshot,
           last.dayKey == summary.dayKey,
           last.hasBiometricData,
           last.isMock == summary.isMock {
            return
        }
        manager.publishSnapshot(
            summary: summary,
            rawMetrics: rawMetrics,
            journalEntry: activeJournalStore.entry(for: summary.dayKey),
            hasBiometricData: currentDayHasBiometricData,
            themeAccentModeRaw: selectedTheme.rawValue,
            historySamples: watchSyncHistorySamples,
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
        handleDayChange()
        if !isToday {
            // iPhone ficou parado num dia passado: o Watch só recebe o dia de hoje, então ficava sem atualizar
            // até a pessoa voltar para Hoje. Com o app fora da tela, volta para Hoje e recalcula; com o app
            // aberto num dia passado, não mexe no que a pessoa está vendo.
            guard !isSceneActive else { return }
            selectedDate = calendar.startOfDay(for: Date())
        }
        if hasFreshLoadedDay(maxAge: Self.todayTTL) {
            publishWatchSnapshotIfEligible()
        } else {
            // Recalcula Hoje com baselines do disco (antes: refazia 60 dias de queries a cada pedido).
            triggerDayLoad()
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
        let cache: DailySummaryCache? = shouldUseDiskCache ? summaryCache : nil
        let anchorKey = "\(selectedDayKey)-\(targetMock)-\(manualReloadNonce)"
        func isStillCurrent() -> Bool {
            !Task.isCancelled && selectedDate == targetDate && isMockMode == targetMock
        }
        if loadedHistoryAnchorKey == anchorKey && loadedHistoryDays >= days {
            return
        }

        historyLoadsInFlight += 1
        defer { historyLoadsInFlight -= 1 }

        let dayStart = calendar.startOfDay(for: targetDate)
        let expectedKeys = previousDayKeys(days, before: dayStart)
        var byKey: [String: DailyBaselineSample] = [:]
        if let cache {
            byKey = await Task.detached(priority: .userInitiated) {
                cache.loadBaselineSamples(for: expectedKeys, isMock: targetMock)
            }.value
            guard isStillCurrent() else { return }
        }

        var isComplete = true
        if byKey.count < expectedKeys.count {
            let fetched = await activeSource.fetchBaselineHistory(endingAt: dayStart, days: days)
            guard isStillCurrent() else { return }
            // A fonte devolve um registro por dia: lista vazia é falha, e a próxima visita tenta de novo.
            isComplete = !fetched.isEmpty
            let missing = fetched.filter { byKey[$0.dayKey] == nil }
            for sample in missing { byKey[sample.dayKey] = sample }
            // Véspera e antevéspera quem grava é a carga do dia, pelo motor completo.
            let warmUpKeys = Set(expectedKeys.suffix(BatteryCarryOverResolver.warmUpDays))
            cache?.saveBaselineSamples(
                missing.filter { !warmUpKeys.contains($0.dayKey) },
                isMock: targetMock,
                calendar: calendar
            )
        }

        var summaries: [String: ComputedDaySummary] = [:]
        if let cache {
            summaries = await Task.detached(priority: .userInitiated) {
                cache.loadComputedSummaries(for: expectedKeys, isMock: targetMock)
            }.value
            guard isStillCurrent() else { return }
        }

        // Um período maior do mesmo dia terminou de carregar antes: não encolhe o que já está na tela.
        guard loadedHistoryAnchorKey != anchorKey || loadedHistoryDays <= days else { return }

        historyBaselineSamples = expectedKeys.compactMap { byKey[$0] }
        historyDailySummaries = summaries
        loadedHistoryAnchorKey = isComplete ? anchorKey : nil
        loadedHistoryDays = isComplete ? days : 0
        if selectedDayKey == todayDayKey {
            watchSyncHistorySamples = historyBaselineSamples
            publishWatchSnapshotIfEligible()
        }
    }

    // MARK: - Contas pedidas pelas telas (guardadas em `Memo`)

    private struct BiologyInputs: Equatable {
        let raw: RawDayMetrics?
        let summary: ComputedDaySummary?
        let history: [DailyBaselineSample]
        let profile: BiologyLocalProfile
        let labs: PhenoAgeLabInput?
    }

    /// Histórico carregado e o dia aberto, que ainda não está nele.
    private struct HistoryWithSelectedDay: Equatable {
        let samples: [DailyBaselineSample]
        let summaries: [String: ComputedDaySummary]
        let daySample: DailyBaselineSample?
        let daySummary: ComputedDaySummary?

        func merged() -> (samples: [DailyBaselineSample], summaries: [String: ComputedDaySummary]) {
            guard let daySample, let daySummary else { return (samples, summaries) }
            return (
                samples.filter { $0.dayKey != daySample.dayKey } + [daySample],
                summaries.merging([daySummary.dayKey: daySummary]) { _, selected in selected }
            )
        }
    }

    private struct HistoryInputs: Equatable {
        let metric: HistoryMetricKind
        let range: HistoryRange
        let date: Date
        let history: HistoryWithSelectedDay
        let journal: [String: DailyJournalEntry]
        let goals: UserGoals
    }

    private struct StressPatternInputs: Equatable {
        let range: StressPatternRange
        let date: Date
        let history: HistoryWithSelectedDay
    }

    private var historyWithSelectedDay: HistoryWithSelectedDay {
        HistoryWithSelectedDay(
            samples: historyBaselineSamples,
            summaries: historyDailySummaries,
            daySample: visibleDay?.sample,
            daySummary: visibleDay?.summary
        )
    }

    private var biologyInputs: BiologyInputs {
        BiologyInputs(
            raw: rawMetrics,
            summary: computedSummary,
            history: historyBaselineSamples.isEmpty ? watchSyncHistorySamples : historyBaselineSamples,
            profile: localProfile,
            labs: phenoAgeLabInput
        )
    }

    func buildBiologicalAgeResult() -> BiologicalAgeResult {
        biologyMemo.value(for: biologyInputs) {
            BiologicalAgeEngine.compute(
                rawMetrics: $0.raw,
                summary: $0.summary,
                history: $0.history,
                localProfile: $0.profile,
                phenoAgeInput: $0.labs,
                calendar: calendar
            )
        }
    }

    func buildBiologicalAgeTrend() -> [BiologyTrendPoint] {
        let current = buildBiologicalAgeResult()
        return biologyTrendMemo.value(for: biologyInputs) {
            BiologicalAgeEngine.trend(
                history: $0.history,
                current: current,
                lastDay: $0.raw?.date ?? selectedDate,
                // Mesma idade, sexo e cintura do ponto "Hoje", para os pontos antigos serem comparáveis.
                localProfile: $0.profile.fillingMissing(from: $0.raw),
                phenoAgeInput: $0.labs,
                calendar: calendar
            )
        }
    }

    func buildHistorySeries(
        for metric: HistoryMetricKind,
        range: HistoryRange
    ) -> MetricHistorySeries {
        _ = journalRevision
        let inputs = HistoryInputs(
            metric: metric,
            range: range,
            date: selectedDate,
            history: historyWithSelectedDay,
            journal: activeJournalStore.entries,
            goals: userGoals
        )
        return historyMemo.value(for: inputs) { inputs in
            let history = inputs.history.merged()
            return HistoryEngine.buildSeries(
                metric: inputs.metric,
                range: inputs.range,
                referenceDate: inputs.date,
                baselineHistory: history.samples,
                dailySummaries: history.summaries,
                journalEntries: inputs.journal,
                goals: inputs.goals,
                baselines: inputs.history.daySummary?.baselines,
                calendar: calendar
            )
        }
    }

    func buildStressPatternSummary() -> StressPatternSummary {
        let inputs = StressPatternInputs(
            range: selectedStressPatternRange,
            date: selectedDate,
            history: historyWithSelectedDay
        )
        return stressPatternMemo.value(for: inputs) { inputs in
            let history = inputs.history.merged()
            return StressAnalyticsEngine.buildPatternSummary(
                range: inputs.range,
                referenceDate: inputs.date,
                todayStress: inputs.history.daySummary?.stress,
                baselineHistory: history.samples,
                dailySummaries: history.summaries,
                now: Date(),
                calendar: calendar
            )
        }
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
        if !force && loadedActivityKey == key && Date().timeIntervalSince(loadedActivityAt) < Self.todayTTL {
            return
        }

        activityLoadsInFlight += 1
        defer { activityLoadsInFlight -= 1 }

        let result = await activeSource.fetchWorkouts(for: targetPeriod, referenceDate: Date())
        guard !Task.isCancelled else { return }
        guard selectedActivityPeriod == targetPeriod && isMockMode == targetMock else { return }

        activityWorkoutsError = result.error
        if result.error != nil, loadedActivityKey == key {
            return // refresh que falhou: a lista deste mesmo período continua na tela, com o aviso
        }
        if activityWorkouts != result.workouts { activityWorkouts = result.workouts }
        activityWorkoutsPeriod = targetPeriod
        loadedActivityKey = result.error == nil ? key : nil
        loadedActivityAt = Date()

        if shouldAutoOpenFirstWorkoutDetail, let first = result.workouts.first {
            shouldAutoOpenFirstWorkoutDetail = false
            selectedWorkoutForDetail = first
        }
    }

    func loadWorkoutDetail(for workout: RawWorkoutSummary) async {
        let targetMock = isMockMode
        requestedWorkoutDetailID = workout.id
        if activeWorkoutDetail?.summary.id != workout.id {
            activeWorkoutDetail = nil
        }

        let detail = await activeSource.fetchWorkoutDetail(
            for: workout,
            allLoadedWorkouts: activityWorkouts,
            maxHeartRateBpm: effectiveMaxHeartRateBpm
        )
        // Outro treino foi aberto enquanto este carregava: o resultado não é mais o da tela.
        guard !Task.isCancelled, isMockMode == targetMock, requestedWorkoutDetailID == workout.id else { return }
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
        await loadRawMetrics(force: true)
    }

    func fetchTodaySteps() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }

        let source = activeSource
        stepsResult = await source.fetchTodaySteps()
    }

    /// Esvazia o que veio do Saúde ou do cache. Quem chama muda o `reloadKey`, e a tela carrega de novo.
    private func discardLoadedData() {
        cancelDayLoad()
        rmssdBackfillTask?.cancel()
        loadedDay = nil
        dayReadErrorMessage = nil
        historyBaselineSamples = []
        historyDailySummaries = [:]
        watchSyncHistorySamples = []
        loadedHistoryAnchorKey = nil
        loadedHistoryDays = 0
        loadedActivityKey = nil
    }

    func toggleMode() {
        discardLoadedData()
        isMockMode.toggle()
        authResult = nil
        stepsResult = nil
        activityWorkouts = []
        activityWorkoutsError = nil
        activeWorkoutDetail = nil
        selectedWorkoutForDetail = nil
        activeHistoryRequest = nil
        syncJournalState()
        updateHeartObservers()
    }

    func clearAllCache() {
        discardLoadedData()
        summaryCache.clearAll()
        rmssdCheckedNights = []
        lastCacheClearDate = Date()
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
