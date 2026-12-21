import Foundation
import XCTest
@testable import VitalPulse

/// Revisão master: regras compartilhadas que não dependem de um dia inteiro sintético
/// (os cenários de dia completo ficam em `BiometricEnginesAuditTests`).
final class MasterAuditSuiteTests: XCTestCase {
    private var calendar: Calendar!
    private var tempDir: URL!
    /// 15/06/2026 00:00 em São Paulo.
    private var day: Date!

    override func setUpWithError() throws {
        try super.setUpWithError()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Sao_Paulo"))
        calendar = cal
        day = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 6, day: 15)))
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MasterAudit-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        // O diário grava em fila própria: apagar a pasta com gravação no meio falha.
        JournalStore.ioQueue.sync {}
        try FileManager.default.removeItem(at: tempDir)
        try super.tearDownWithError()
    }

    private func workout(
        startMinute: Double,
        minutes: Double,
        avgHR: Double? = 150,
        kcal: Double? = 300,
        watch: Bool = false,
        source: String = "App"
    ) -> RawWorkoutSummary {
        let start = day.addingTimeInterval(startMinute * 60)
        return RawWorkoutSummary(
            id: UUID(), activityTypeCode: 37, activityName: "Corrida",
            startDate: start, endDate: start.addingTimeInterval(minutes * 60), durationSeconds: minutes * 60,
            activeEnergyKcal: kcal, distanceMeters: nil, avgHeartRateBpm: avgHR, maxHeartRateBpm: avgHR.map { $0 + 10 },
            hasGPSRoute: false, routePointCount: 0, routePoints: [], sourceName: source, isWatchSource: watch
        )
    }

    // MARK: - Ingestão

    func testSameWorkoutFromTwoAppsCountsOnceAndWatchWins() {
        let watch = workout(startMinute: 420, minutes: 45, watch: true, source: "Apple Watch")
        let strava = workout(startMinute: 421, minutes: 46, source: "Strava")
        let evening = workout(startMinute: 1_110, minutes: 30, source: "Strava")
        let broken = workout(startMinute: 600, minutes: 0)
        let kept = ActivityEngine.removingOverlappingDuplicates([strava, evening, broken, watch])
        XCTAssertEqual(kept.map(\.id), [evening.id, watch.id])

        // Treinos encostados (não sobrepostos) são duas sessões.
        let next = workout(startMinute: 465, minutes: 20)
        XCTAssertEqual(ActivityEngine.removingOverlappingDuplicates([watch, next]).count, 2)

        // Um pedaço de 5 min do relógio não substitui a corrida de 1 h do iPhone.
        let long = workout(startMinute: 420, minutes: 60)
        let fragment = workout(startMinute: 420, minutes: 5, watch: true)
        XCTAssertEqual(ActivityEngine.removingOverlappingDuplicates([fragment, long]).map(\.id), [long.id])
    }

    func testVitalPlausibilityRejectsArtifactsInsteadOfClamping() {
        XCTAssertEqual(VitalPlausibility.spo2Percent(fromHealthKit: 0.97), 97)
        XCTAssertNil(VitalPlausibility.spo2Percent(fromHealthKit: 0.42))
        XCTAssertNil(VitalPlausibility.valid(120, in: VitalPlausibility.spo2PercentRange))
        XCTAssertNil(VitalPlausibility.valid(3, in: VitalPlausibility.respiratoryRateRange))
        XCTAssertNil(VitalPlausibility.valid(61, in: VitalPlausibility.respiratoryRateRange))
        XCTAssertNil(VitalPlausibility.valid(29.9, in: VitalPlausibility.wristTemperatureCelsiusRange))
        XCTAssertNil(VitalPlausibility.valid(Double.nan, in: VitalPlausibility.heartRateRange))
        let heartRates: [(Double, Bool)] = [(0, false), (24, false), (25, true), (240, true), (260, false)]
        for (value, isValid) in heartRates {
            XCTAssertEqual(TimedMetricSample(value: value, date: day, sourceName: "").isPlausibleHeartRate, isValid, "\(value) bpm")
        }
        let variabilities: [(Double, Bool)] = [(-5, false), (0, false), (300, true), (301, false)]
        for (value, isValid) in variabilities {
            XCTAssertEqual(TimedMetricSample(value: value, date: day, sourceName: "").isPlausibleHRV, isValid, "\(value) ms")
        }
    }

    // MARK: - Dias de calendário

    /// Na troca de horário um dia tem 23 h ou 25 h: avançar "1 dia" continua caindo na meia-noite seguinte.
    func testCalendarDaysSurviveDaylightSaving() throws {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        for (month, dayOfMonth, hours) in [(3, 8, 23.0), (11, 1, 25.0)] {
            let start = try XCTUnwrap(newYork.date(from: DateComponents(year: 2026, month: month, day: dayOfMonth)))
            let next = newYork.addingDays(1, to: start)
            XCTAssertEqual(next, newYork.startOfDay(for: next))
            XCTAssertEqual(next.timeIntervalSince(start), hours * 3_600)
        }
    }

    func testDayKeyRoundTripRejectsImpossibleDates() {
        XCTAssertEqual(DayKey.date(from: "2026-06-15", calendar: calendar), day)
        for key in ["", "hoje", "2026-02-31", "2026-6-15", "2026-06"] {
            XCTAssertNil(DayKey.date(from: key, calendar: calendar), key)
        }
    }

    // MARK: - Bateria

    /// As parcelas mostradas na tela somam sempre o total, sem sobra de arredondamento.
    func testApportionAlwaysClosesOnTotal() {
        XCTAssertEqual(BodyBatteryEngine.apportion([10.4, 5.4, 3.2], total: 19), [11, 5, 3])
        XCTAssertEqual(BodyBatteryEngine.apportion([0.5, 0.5], total: 1), [1, 0])
        XCTAssertEqual(BodyBatteryEngine.apportion([0, 0, 0], total: 0), [0, 0, 0])
        let parts = [22.31, 7.49, 11.77, 9.02]
        XCTAssertEqual(BodyBatteryEngine.apportion(parts, total: 51).reduce(0, +), 51)
    }

    func testFirstDayCeilingStaysBetween55And85() {
        XCTAssertEqual(BodyBatteryEngine.firstDaySleepCeiling(sleepScore: nil), 55)
        XCTAssertEqual(BodyBatteryEngine.firstDaySleepCeiling(sleepScore: 0), 55)
        XCTAssertEqual(BodyBatteryEngine.firstDaySleepCeiling(sleepScore: 100), 85, accuracy: 1e-9)
    }

    func testBatteryBandCutsAreSharedByEveryScreen() {
        let expected: [(Int, BatteryLevelBand)] = [(0, .low), (39, .low), (40, .medium), (69, .medium), (70, .high), (100, .high)]
        for (level, band) in expected { XCTAssertEqual(BatteryLevelBand(level: level), band, "\(level)%") }
        XCTAssertEqual(BatteryLevelBand(level: 11).label, "Recarregar")
    }

    // MARK: - Atividade

    /// Coach e cartões leem o mesmo total; a FC média pesa a duração (10 min de aquecimento não valem 1 h de corrida).
    func testWorkoutTotalsMatchCoachDigestAndWeightHeartRateByDuration() {
        let workouts = [
            workout(startMinute: 420, minutes: 10, avgHR: 100, kcal: 40),
            workout(startMinute: 440, minutes: 60, avgHR: 160, kcal: 600),
            workout(startMinute: 1_080, minutes: 30, avgHR: nil, kcal: nil)
        ]
        let totals = WorkoutTotals(workouts)
        XCTAssertEqual(totals.count, 3)
        XCTAssertEqual(totals.minutes, 100)
        XCTAssertEqual(totals.activeKcal, 640)
        XCTAssertEqual(totals.kcalPerSession, 320, "Treino sem energia registrada não puxa a média para baixo")
        XCTAssertEqual(totals.averageHeartRateBpm, 151)

        let digest = WeeklyActivityDigest.build(
            workouts: workouts, referenceDate: day.addingTimeInterval(20 * 3_600), status: .active, calendar: calendar
        )
        XCTAssertEqual(digest.workoutCount, totals.count)
        XCTAssertEqual(digest.totalMinutes, totals.minutes)
        XCTAssertEqual(digest.totalActiveKcal, totals.activeKcal)
        XCTAssertEqual(digest.averageHeartRateBpm, totals.averageHeartRateBpm)
        XCTAssertEqual(digest.formattedDuration, "1h 40m")

        let empty = WorkoutTotals([])
        XCTAssertEqual(empty.minutes, 0)
        XCTAssertNil(empty.averageHeartRateBpm)
        XCTAssertNil(empty.kcalPerSession)
    }

    func testHeartRateDownsampleKeepsPeakValleyAndLimit() {
        let samples = (0..<5_000).map { index -> TimedMetricSample in
            let value = index == 1_234 ? 199.0 : (index == 3_456 ? 48.0 : 120 + 10 * sin(Double(index) / 40))
            return TimedMetricSample(value: value, date: day.addingTimeInterval(Double(index)), sourceName: "Apple Watch")
        }
        let reduced = ActivityEngine.downsampleHeartRate(samples)
        XCTAssertLessThanOrEqual(reduced.count, 240)
        XCTAssertEqual(reduced.map(\.value).max(), 199)
        XCTAssertEqual(reduced.map(\.value).min(), 48)
        XCTAssertEqual(reduced.map(\.date), reduced.map(\.date).sorted())
        XCTAssertEqual(ActivityEngine.downsampleHeartRate(Array(samples.prefix(100))).count, 100)
    }

    // MARK: - Séries prontas para gráfico

    /// O trecho sem leitura vira segmento próprio e divide o ponto de fronteira, para a linha não abrir fenda.
    func testTimelineCurveSplitsAtGapsSharingBoundaryPoint() {
        let gaps = [false, false, true, true, false]
        let points = gaps.enumerated().map { index, isGap in
            TimelineChartPoint(
                id: index, hourOfDay: Double(index), date: day.addingTimeInterval(Double(index) * 3_600),
                batteryValue: 80 - index * 5, deltaFromStart: 0, phase: .awake, isGap: isGap
            )
        }
        let segments = TimelineCurveSegment.split(points)
        XCTAssertEqual(segments.map(\.isGap), [false, true, false])
        XCTAssertEqual(segments.map { $0.points.map(\.id) }, [[0, 1, 2], [2, 3, 4], [4]])
        XCTAssertEqual(segments.first?.minLevel, 70)
        XCTAssertTrue(TimelineCurveSegment.split([]).isEmpty)
    }

    func testPersonalRangeBarPosition() throws {
        XCTAssertEqual(try XCTUnwrap(PersonalRangeBar.position(of: 50, low: 40, high: 60)), 0.5, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(PersonalRangeBar.position(of: 60, low: 40, high: 60)), 0.7, accuracy: 1e-9)
        XCTAssertEqual(PersonalRangeBar.position(of: 900, low: 40, high: 60), 0.94)
        XCTAssertEqual(PersonalRangeBar.position(of: -900, low: 40, high: 60), 0.06)
        XCTAssertNil(PersonalRangeBar.position(of: nil, low: 40, high: 60))
        XCTAssertNil(PersonalRangeBar.position(of: Double.nan, low: 40, high: 60))
        XCTAssertNil(PersonalRangeBar.position(of: 50, low: 60, high: 60))
    }

    /// Meses sem 14 dias de histórico ficam de fora, e o último ponto é o resultado de hoje (nada de linha inventada).
    func testBiologyTrendOnlyUsesMonthsWithHistory() {
        let history = (0..<100).map { offset -> DailyBaselineSample in
            let date = calendar.addingDays(-offset, to: day)
            return DailyBaselineSample(
                dayKey: DayKey.string(for: date, calendar: calendar), date: date,
                totalSleepMinutes: 450, remMinutes: 95, deepMinutes: 70,
                restingHeartRateBpm: 56, sleepHeartRateAvgBpm: 52, hrvSdnAvgMs: 48,
                respiratoryRateAvg: 14, wristTemperatureCelsius: 36.3, activeEnergyKcal: 420, dailyTrainingLoad: 35
            )
        }
        let profile = BiologyLocalProfile(firstName: "", ageYearsOverride: 32, biologicalSexOverride: .male, waistCircumferenceCm: 82)
        let current = BiologicalAgeEngine.compute(
            rawMetrics: nil, summary: nil, history: history, localProfile: profile, calendar: calendar
        )
        // 100 dias: há 30 e 60 dias havia 70 e 40 dias; há 90, só 10.
        let trend = BiologicalAgeEngine.trend(history: history, current: current, lastDay: day, localProfile: profile, calendar: calendar)
        XCTAssertEqual(trend.map(\.monthsAgo), [2, 1, 0])
        XCTAssertEqual(trend.last?.biologicalAgeYears, current.biologicalAgeYears)
        XCTAssertEqual(trend.map(\.label), ["-2m", "-1m", "Hoje"])

        let newUser = BiologicalAgeEngine.trend(history: [], current: current, lastDay: day, localProfile: profile, calendar: calendar)
        XCTAssertEqual(newUser.map(\.monthsAgo), [0])
    }

    func testMemoRecomputesOnlyWhenInputChanges() {
        var memo = Memo<Int, String>()
        var computations = 0
        func read(_ input: Int) -> String {
            memo.value(for: input) { computations += 1; return "#\($0)" }
        }
        XCTAssertEqual([read(1), read(1), read(2), read(2), read(1)], ["#1", "#1", "#2", "#2", "#1"])
        XCTAssertEqual(computations, 3)
    }

    // MARK: - Formatos

    func testFormatsArePortugueseAnd24Hours() throws {
        let afternoon = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 16, minute: 4)))
        XCTAssertEqual(DateFormat.time.string(from: afternoon), "16:04")
        XCTAssertEqual(DateFormat.dayMonth.string(from: afternoon), "5 dez")
        XCTAssertEqual(DateFormat.numericDayMonth.string(from: afternoon), "05/12")
        XCTAssertEqual(DecimalFormat.string(1.5, digits: 1), "1,5")
        XCTAssertEqual(DecimalFormat.string(12_345), "12.345")
        XCTAssertEqual([0.24, -0.24, -0.04].map { DecimalFormat.signed($0, digits: 1) }, ["+0,2", "-0,2", "0,0"])
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: 645), "10h 45m")
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: 425), "7h 05m")
    }

    func testStressShortTitleDropsEnglishSuffixOnly() {
        XCTAssertEqual(ThemeAssetResolver(mode: .solarpunk).stressZoneShortTitle(for: .great), "FLORESCENDO")
        XCTAssertEqual(ThemeAssetResolver(mode: .pitWall).stressZoneShortTitle(for: .payAttention), "YELLOW FLAG")
        for mode in AppThemeMode.allCases {
            for zone in StressMoodLevel.allCases {
                let title = ThemeAssetResolver(mode: mode).stressZoneShortTitle(for: zone)
                XCTAssertFalse(title.isEmpty || title.contains("//"), "\(mode)/\(zone): \(title)")
            }
        }
    }

    // MARK: - Diário

    /// Arquivo corrompido: o original fica guardado ao lado, o diário recomeça vazio e volta a gravar.
    func testCorruptedJournalIsPreservedNotOverwritten() throws {
        let file = tempDir.appendingPathComponent("journal.json")
        try Data("{ quebrado".utf8).write(to: file)

        let store = JournalStore(baseURL: tempDir)
        XCTAssertTrue(store.isLoaded)
        XCTAssertTrue(store.entries.isEmpty)
        store.updateNote("novo", for: "2026-06-15")
        XCTAssertEqual(JournalStore(baseURL: tempDir).entry(for: "2026-06-15").note, "novo")

        let names = try FileManager.default.contentsOfDirectory(atPath: tempDir.path)
        let backup = try XCTUnwrap(names.first { $0.hasPrefix("journal-ilegivel-") })
        XCTAssertEqual(try Data(contentsOf: tempDir.appendingPathComponent(backup)), Data("{ quebrado".utf8))
    }

    /// Arquivo que existe mas não abre (aqui, uma pasta no lugar dele): nenhuma alteração é aceita nem gravada por cima.
    func testUnreadableJournalRefusesChanges() throws {
        let file = tempDir.appendingPathComponent("journal.json", isDirectory: true)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)

        let store = JournalStore(baseURL: tempDir)
        XCTAssertFalse(store.isLoaded)
        store.updateNote("não pode apagar o diário", for: "2026-06-15")
        XCTAssertTrue(store.entries.isEmpty)
        let checkIn = WatchCheckInPayload(dayKey: "2026-06-15", selectedTagIDs: ["alcohol"], hooperCheckIn: nil, clientTimestamp: day)
        XCTAssertFalse(store.applyWatchCheckIn(checkIn))
        XCTAssertFalse(store.isLoaded)
    }

    // MARK: - Check-in do Watch

    func testCheckInKeepsIdentityAndTimestampThroughJSON() throws {
        let original = WatchCheckInPayload(
            dayKey: "2026-06-15", selectedTagIDs: ["alcohol", "alcohol", "hydration_ok"], hooperCheckIn: nil,
            clientTimestamp: Date(timeIntervalSinceReferenceDate: 803_212_345.678_912_3)
        )
        XCTAssertEqual(original.selectedTagIDs, ["alcohol", "hydration_ok"])
        XCTAssertEqual(try WatchCheckInPayload.decode(from: original.encodedJSON()), original)

        // Reenvio do mesmo check-in: o diário termina igual, com uma entrada só.
        let store = JournalStore(baseURL: tempDir)
        store.applyWatchCheckIn(original)
        let first = store.entries
        store.applyWatchCheckIn(try WatchCheckInPayload.decode(from: original.encodedJSON()))
        XCTAssertEqual(store.entries, first)
        XCTAssertEqual(JournalStore(baseURL: tempDir).entries.count, 1)
    }

    func testCheckInFromOlderWatchVersionStillDecodes() throws {
        let legacy = #"{"dayKey":"2026-06-15","selectedTagIDs":["alcohol"],"clientTimestamp":1781532000}"#
        let payload = try WatchCheckInPayload.decode(from: Data(legacy.utf8))
        XCTAssertTrue(payload.isValid)
        XCTAssertEqual(payload.selectedTagIDs, ["alcohol"])
    }

    func testTagListIsBoundedInSnapshotAndCheckIn() {
        let many = (0..<200).map { "tag_\($0)" } + [String(repeating: "x", count: 500)]
        let limited = WatchSyncSnapshot.limitedTagIDs(many)
        XCTAssertEqual(limited.count, WatchSyncSnapshot.maxTagIDs)
        XCTAssertEqual(limited.first, "tag_0")
        XCTAssertEqual(WatchSyncSnapshot.limitedTagIDs([String(repeating: "x", count: 500)]), [])
    }

    // MARK: - Assistente

    private struct StubProvider: VitalAgentProvider {
        let displayName: String
        let result: Result<String, Error>
        func send(messages: [AgentChatMessage], systemContext: String) async throws -> String { try result.get() }
    }

    /// Interromper a resposta não é "sem internet": o modelo local não responde no lugar.
    func testCancelledAnswerNeverTriggersOfflineFallback() async throws {
        let local = StubProvider(displayName: "Local", result: .success("resposta local"))
        func router(_ error: Error) -> FallbackAgentRouter {
            FallbackAgentRouter(
                primary: StubProvider(displayName: "Nuvem", result: .failure(error)), fallback: local, fallbackEnabled: true
            )
        }
        do {
            _ = try await router(CancellationError()).send(messages: [], systemContext: "")
            XCTFail("O cancelamento deveria chegar a quem pediu")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
        let offline = try await router(AgentProviderError.timeout).send(messages: [], systemContext: "")
        XCTAssertTrue(offline.usedOfflineFallback)
        XCTAssertEqual(offline.text, "resposta local")
    }

    /// A chave e os dados de saúde nunca saem por conexão sem criptografia.
    func testAssistantRefusesPlainHTTP() throws {
        for url in ["http://api.example.com/v1", "ftp://api.example.com", "api.example.com", ""] {
            XCTAssertThrowsError(try OpenAICompatibleAgentProvider.chatCompletionsURL(from: url), url)
        }
        XCTAssertEqual(
            try OpenAICompatibleAgentProvider.chatCompletionsURL(from: "https://api.example.com/v1/").absoluteString,
            "https://api.example.com/v1/chat/completions"
        )
    }
}
