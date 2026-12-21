import Foundation
import XCTest
@testable import VitalPulse

/// Auditoria forense (Fase 7): cada teste trava a regressão de um bug corrigido.
final class AuditRegressionTests: XCTestCase {
    private let calendar = Calendar.current
    private var tempDir: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AuditRegressionTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        // Diário e cache gravam em fila própria: apagar a pasta com gravação no meio falha.
        JournalStore.ioQueue.sync {}
        DailySummaryCache.ioQueue.sync {}
        if let tempDir, FileManager.default.fileExists(atPath: tempDir.path) {
            try FileManager.default.removeItem(at: tempDir)
        }
        try super.tearDownWithError()
    }

    // MARK: - P0-1: Bateria 99% no boot

    /// Cold start: o disco só tem a estimativa grosseira de ontem (99) e nenhum resumo. O carry-over
    /// tem de sair da cadeia D-2 → D-1 pelo motor completo, nunca do 99.
    func testColdStartCarryOverComesFromFullEngineChainNotCrudeEstimate() async throws {
        let now = Date()
        let target = try day(-10, from: now)
        let d1 = try day(-1, from: target)
        let d2 = try day(-2, from: target)
        let cache = makeCache()
        let crude = crudeBaseline(for: d1, endLevel: 99)
        cache.saveBaselineSamples([crude], isMock: true, referenceNow: now, calendar: calendar)

        let source = RecordingSource()
        let resolution = await resolver(source: source, cache: cache, now: now)
            .resolve(before: target, history: [crude.dayKey: crude])

        // Mesma cadeia feita à mão: D-2 parte do padrão, D-1 parte do fim real de D-2.
        let mock = MockDataSource()
        let rawD2 = await mock.fetchRawMetrics(for: d2)
        let summaryD2 = BiometricPipeline.compute(
            rawMetrics: rawD2, history: [], previousDayEndingBattery: nil, isMock: true,
            cachedHistoryDaysCount: 0, now: now, calendar: calendar
        )
        let sampleD2 = DailyBaselineSample.make(from: rawD2, summary: summaryD2, calendar: calendar)
        let rawD1 = await mock.fetchRawMetrics(for: d1)
        let summaryD1 = BiometricPipeline.compute(
            rawMetrics: rawD1, history: [sampleD2], previousDayEndingBattery: summaryD2.bodyBattery.left,
            isMock: true, cachedHistoryDaysCount: 1, now: now, calendar: calendar
        )

        let carry = try XCTUnwrap(resolution.endingLevel)
        XCTAssertEqual(carry, summaryD1.bodyBattery.left, "Carry-over = fim real de ontem pelo motor completo")
        XCTAssertNotEqual(carry, 99, "Nunca a estimativa grosseira saturada")
        XCTAssertEqual(source.fetchedDayKeys, [DayKey.string(for: d2), DayKey.string(for: d1)], "Mais antigo primeiro")
        XCTAssertEqual(resolution.recomputedSamples.map(\.dayKey), [DayKey.string(for: d2), DayKey.string(for: d1)])

        // O disco agora guarda ontem pelo motor completo (o 99 grosseiro foi substituído).
        let cachedD1 = try XCTUnwrap(cache.loadComputedSummary(for: d1, isMock: true, referenceNow: now, calendar: calendar))
        XCTAssertEqual(cachedD1.bodyBattery.left, carry)
        let baselineD1 = try XCTUnwrap(cache.loadBaselineSamples(for: [crude.dayKey], isMock: true)[crude.dayKey])
        XCTAssertEqual(baselineD1.batteryEndOfDay, carry)

        // Hoje começa a partir do carry-over real (+ só a recarga do sono antes da meia-noite).
        let rawToday = await mock.fetchRawMetrics(for: target)
        let today = BiometricPipeline.compute(
            rawMetrics: rawToday, history: [], previousDayEndingBattery: carry, isMock: true, now: now, calendar: calendar
        )
        XCTAssertLessThan(today.bodyBattery.startLevel, 99)
        XCTAssertGreaterThanOrEqual(today.bodyBattery.startLevel, carry)
        XCTAssertEqual(
            today.bodyBattery.inputsBreakdown.first { $0.label == "Bateria ao dormir" }?.value,
            "\(carry)% (cache de ontem)"
        )
    }

    /// Exemplo do relatório: ontem terminou em 34% → hoje começa do 34% real, nunca de 99%.
    func testTodayStartsFromYesterdaysRealEndingLevel() async throws {
        let target = try day(-4, from: Date())
        let raw = await MockDataSource().fetchRawMetrics(for: target)
        let summary = BiometricPipeline.compute(
            rawMetrics: raw, history: [], previousDayEndingBattery: 34, isMock: true, calendar: calendar
        )
        XCTAssertGreaterThanOrEqual(summary.bodyBattery.startLevel, 34)
        XCTAssertLessThan(summary.bodyBattery.startLevel, 99)
        XCTAssertEqual(summary.bodyBattery.inputsBreakdown.first { $0.label == "Bateria ao dormir" }?.value, "34% (cache de ontem)")
    }

    /// Saúde inacessível (autorização pendente / iPhone bloqueado): sem carry-over e nada no disco.
    func testDegradedDayNeverPoisonsTheCache() async throws {
        let now = Date()
        let target = try day(-10, from: now)
        let d1 = try day(-1, from: target)
        let d2 = try day(-2, from: target)
        let cache = makeCache()
        let source = RecordingSource(failingDayKeys: [DayKey.string(for: d2)])

        let resolution = await resolver(source: source, cache: cache, now: now).resolve(before: target, history: [:])

        XCTAssertNil(resolution.endingLevel, "Dia degradado não vira carry-over")
        XCTAssertTrue(resolution.recomputedSamples.isEmpty)
        XCTAssertNil(cache.loadComputedSummary(for: d2, isMock: true, referenceNow: now, calendar: calendar))
        XCTAssertNil(cache.loadComputedSummary(for: d1, isMock: true, referenceNow: now, calendar: calendar))
        XCTAssertTrue(cache.loadBaselineSamples(for: [DayKey.string(for: d1), DayKey.string(for: d2)], isMock: true).isEmpty)

        XCTAssertTrue(RawDayMetrics.unavailable(for: d1, errorMessage: "negado").hasCoreDataAccessErrors)
        let optionalOnly = rebuilt(await MockDataSource().fetchRawMetrics(for: d1), metricErrors: [
            "Rota GPS (Corrida)": "sem rota",
            "Temperatura do Pulso": "sem dados"
        ])
        XCTAssertFalse(optionalOnly.hasCoreDataAccessErrors, "Métrica opcional ausente não bloqueia o cache")
    }

    /// Ontem já fechado no disco: zero buscas no Saúde.
    func testCachedYesterdayIsReusedWithoutFetching() async throws {
        let now = Date()
        let target = try day(-10, from: now)
        let d1 = try day(-1, from: target)
        let cache = makeCache()
        let raw = await MockDataSource().fetchRawMetrics(for: d1)
        let summary = BiometricPipeline.compute(
            rawMetrics: raw, history: [], previousDayEndingBattery: 40, isMock: true, now: now, calendar: calendar
        )
        cache.saveComputedSummary(summary, referenceNow: now, calendar: calendar)

        let source = RecordingSource()
        let resolution = await resolver(source: source, cache: cache, now: now).resolve(before: target, history: [:])

        XCTAssertEqual(resolution.endingLevel, summary.bodyBattery.left)
        XCTAssertTrue(source.fetchedDayKeys.isEmpty)
        XCTAssertTrue(resolution.recomputedSamples.isEmpty)
    }

    /// Ontem salvo cedo (antes do sync tardio do Watch) expira em 30 min; salvo depois de D+1 12:00 é final.
    func testProvisionalYesterdaySummaryExpires() async throws {
        let yesterday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 10)))
        let today = try day(1, from: yesterday)
        let at = { (hour: Int, minute: Int) throws -> Date in
            try XCTUnwrap(self.calendar.date(bySettingHour: hour, minute: minute, second: 0, of: today))
        }
        let raw = await MockDataSource().fetchRawMetrics(for: yesterday)
        let summary = BiometricPipeline.compute(
            rawMetrics: raw, history: [], previousDayEndingBattery: 50, isMock: true, now: try at(7, 0), calendar: calendar
        )

        let early = makeCache()
        early.saveComputedSummary(summary, referenceNow: try at(7, 0), calendar: calendar)
        XCTAssertNotNil(early.loadComputedSummary(for: yesterday, isMock: true, referenceNow: try at(7, 10), calendar: calendar))
        XCTAssertNil(early.loadComputedSummary(for: yesterday, isMock: true, referenceNow: try at(8, 0), calendar: calendar),
                     "Provisório velho é recalculado (pega o sync tardio do Watch)")

        let settled = DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("settled", isDirectory: true))
        settled.saveComputedSummary(summary, referenceNow: try at(13, 0), calendar: calendar)
        XCTAssertNotNil(settled.loadComputedSummary(for: yesterday, isMock: true, referenceNow: try at(22, 0), calendar: calendar))
    }

    // MARK: - Sono

    /// 23:20 → 06:50 conta uma vez, no dia do despertar; `inBed` e duplicatas não inflam.
    func testOvernightSleepCountsOnceAndIgnoresInBedAndDuplicates() throws {
        let wakeDay = try day(-5, from: Date())
        let previousDay = try day(-1, from: wakeDay)
        let bedtime = try XCTUnwrap(calendar.date(bySettingHour: 23, minute: 20, second: 0, of: previousDay))
        let wake = try XCTUnwrap(calendar.date(bySettingHour: 6, minute: 50, second: 0, of: wakeDay))
        let samples = [
            SleepSampleInput(startDate: bedtime.addingTimeInterval(-20 * 60), endDate: wake.addingTimeInterval(10 * 60), stage: .inBed),
            SleepSampleInput(startDate: bedtime, endDate: wake, stage: .core),
            SleepSampleInput(startDate: bedtime, endDate: wake, stage: .core),
            SleepSampleInput(startDate: bedtime, endDate: wake, stage: .core, isWatchSource: false)
        ]

        let wakeDayResult = SleepEpisodeClassifier.classify(
            samples: samples, dayStart: wakeDay, dayEnd: try day(1, from: wakeDay), calendar: calendar
        )
        XCTAssertEqual(wakeDayResult.primarySummary.totalAsleepMinutes, 450)
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: wakeDayResult.primarySummary.totalAsleepMinutes), "7h 30m")
        XCTAssertTrue(wakeDayResult.naps.isEmpty)

        let previousDayResult = SleepEpisodeClassifier.classify(
            samples: samples, dayStart: previousDay, dayEnd: wakeDay, calendar: calendar
        )
        XCTAssertEqual(previousDayResult.primarySummary.totalAsleepMinutes, 0, "A noite seguinte não entra no dia anterior")
        XCTAssertTrue(previousDayResult.naps.isEmpty, "Nem como cochilo")
    }

    // MARK: - Stress

    /// FC 0/>230 bpm/NaN e VFC <= 0 saem na fronteira: resultado idêntico ao dia limpo e Mín ≤ Atual ≤ Pico.
    func testStressIgnoresSensorArtifactsAndKeepsMinCurrentPeakOrder() async throws {
        let target = try day(-3, from: Date())
        let mockRaw = await MockDataSource().fetchRawMetrics(for: target)
        let artifacts = (0..<24).flatMap { hour -> [TimedMetricSample] in
            let t = target.addingTimeInterval(Double(hour) * 3600 + 60)
            return [
                TimedMetricSample(value: 0, date: t, sourceName: "Watch"),
                TimedMetricSample(value: 250, date: t.addingTimeInterval(20), sourceName: "Watch"),
                TimedMetricSample(value: .nan, date: t.addingTimeInterval(40), sourceName: "Watch")
            ]
        }
        let badHRV = [
            TimedMetricSample(value: 0, date: target.addingTimeInterval(3 * 3600), sourceName: "Watch"),
            TimedMetricSample(value: -12, date: target.addingTimeInterval(4 * 3600), sourceName: "Watch")
        ]
        let clean = rebuilt(mockRaw)
        let noisy = rebuilt(mockRaw, heartRateSamples: mockRaw.heartRateSamples + artifacts, hrvSamples: mockRaw.hrvSamples + badHRV)

        XCTAssertTrue(noisy.heartRateSamples.allSatisfy(\.isPlausibleHeartRate))
        XCTAssertEqual(noisy.heartRateSamples.count, clean.heartRateSamples.count)
        XCTAssertEqual(noisy.hrvSamples.count, clean.hrvSamples.count)

        let baselines = BaselineEngine.compute(rawMetrics: clean, todayDailyLoad: 0, history: [], calendar: calendar)
        let cleanStress = StressEngine.compute(rawMetrics: clean, baselines: baselines, calendar: calendar)
        let noisyStress = StressEngine.compute(rawMetrics: noisy, baselines: baselines, calendar: calendar)
        XCTAssertEqual(noisyStress, cleanStress, "Artefatos não mexem no Stress")

        for stress in [cleanStress, StressEngine.compute(rawMetrics: mockRaw, baselines: baselines, calendar: calendar)] {
            let lowest = try XCTUnwrap(stress.lowest)
            let current = try XCTUnwrap(stress.current)
            let highest = try XCTUnwrap(stress.highest)
            XCTAssertLessThanOrEqual(lowest, current)
            XCTAssertLessThanOrEqual(current, highest)
            XCTAssertTrue(stress.blocks.compactMap(\.value).allSatisfy { (0...100).contains($0) })
        }
    }

    // MARK: - Baselines

    /// 0, 1 e 2 noites idênticas (desvio padrão 0): nenhum NaN/Inf em lugar nenhum do relatório.
    func testBaselinesWithFewOrIdenticalSamplesStayFinite() async throws {
        let target = try day(-2, from: Date())
        let raw = await MockDataSource().fetchRawMetrics(for: target)
        for count in [0, 1, 2] {
            let history = try (1...max(count, 1)).prefix(count).map { offset -> DailyBaselineSample in
                let date = try day(-offset, from: target)
                return DailyBaselineSample(
                    dayKey: DayKey.string(for: date, calendar: calendar), date: date,
                    totalSleepMinutes: 420, remMinutes: 90, deepMinutes: 60,
                    restingHeartRateBpm: 55, sleepHeartRateAvgBpm: 52, hrvSdnAvgMs: 45,
                    respiratoryRateAvg: 14, wristTemperatureCelsius: 36.4, activeEnergyKcal: 450,
                    dailyTrainingLoad: 40, nightLnSDNN: log(45), nightLnRMSSD: log(38),
                    nightLowest30mHRBpm: 50, sleepEfficiency: 0.92, batteryEndOfDay: 30,
                    bedtimeOffsetMinutes: 0, wakeHourLocal: 6.5, oxygenSaturationPercent: 97
                )
            }
            let report = BaselineEngine.compute(rawMetrics: raw, todayDailyLoad: 40, history: history, calendar: calendar)
            let bad = nonFiniteDoublePaths(in: report)
            XCTAssertTrue(bad.isEmpty, "\(count) noites → valores não finitos em \(bad)")

            let summary = BiometricPipeline.compute(rawMetrics: raw, history: history, previousDayEndingBattery: 30, isMock: true, calendar: calendar)
            XCTAssertTrue((5...100).contains(summary.bodyBattery.left))
            XCTAssertTrue(summary.bodyBattery.timeline.allSatisfy { (5...100).contains($0.level) })
        }
    }

    // MARK: - Atividade × Coach

    /// "7 dias" = hoje + 6 dias anteriores (antes a busca trazia 8 dias e divergia do Coach).
    func testSevenDayWindowIncludesTodayAndSixPreviousDays() throws {
        let reference = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 10)))
        let start = try XCTUnwrap(ActivityPeriodFilter.days7.windowStart(endingOn: reference, calendar: calendar))
        XCTAssertEqual(start, try day(-6, from: reference))
        XCTAssertEqual(ActivityPeriodFilter.days30.windowStart(endingOn: reference, calendar: calendar), try day(-29, from: reference))
        XCTAssertNil(ActivityPeriodFilter.all.windowStart(endingOn: reference, calendar: calendar))
    }

    // MARK: - Watch

    func testSnapshotOrderingAcrossDays() throws {
        let base = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 9)))
        let today = WatchSyncSnapshot.mockSample(for: base, calendar: calendar)
        var lateYesterday = WatchSyncSnapshot.mockSample(for: try day(-1, from: base), calendar: calendar)
        lateYesterday.generatedAt = base.addingTimeInterval(3600)  // resposta atrasada de ontem, carimbada depois
        var olderToday = today
        olderToday.generatedAt = today.generatedAt.addingTimeInterval(-60)
        var newerToday = today
        newerToday.generatedAt = today.generatedAt.addingTimeInterval(60)

        XCTAssertTrue(lateYesterday.isOlder(than: today), "Outro dia anterior nunca sobrescreve hoje")
        XCTAssertTrue(olderToday.isOlder(than: today))
        XCTAssertFalse(newerToday.isOlder(than: today))
        XCTAssertFalse(today.isOlder(than: lateYesterday))
        XCTAssertFalse(today.isOlder(than: today), "Reaplicar o mesmo snapshot é idempotente")
    }

    /// Pior caso realista: todos os campos no máximo, textos longos, séries cheias (já reduzidas a 48 pontos).
    func testWorstCaseSnapshotStaysUnder32KB() throws {
        let longText = String(repeating: "Recuperação parassimpática ", count: 8)
        let contributors = (0..<10).map {
            BatteryContributor(id: "factor-\($0)", label: "\(longText)\($0)", symbolName: "bed.double.fill",
                               pointsDelta: $0.isMultiple(of: 2) ? 99 : -99, detailText: longText)
        }
        let histories = (0..<10).map { index in
            WatchMetricHistory(
                metricID: "metric-\(index)", title: longText, unit: "bpm", currentDisplayValue: "123,4 bpm",
                statusText: longText, statusToneRaw: "warning",
                recentPoints: (0..<60).map { Double($0) * 1.123456789 },
                baselineMin: 12.3456789, baselineMax: 98.7654321, rangeDisplayText: longText,
                trends: (0..<10).map {
                    WatchMetricTrendDelta(windowLabel: "\($0)d", deltaText: "+12,3 \(longText)", directionRaw: "up", isPositive: true)
                }
            )
        }
        let snapshot = WatchSyncSnapshot(
            dayKey: "2026-06-15", generatedAt: Date(), isMock: false, themeAccentModeRaw: "californiaSurf",
            batteryLevel: 100, batteryCharged: 100, batteryDrained: 100, confidenceBadge: "Confiança Média",
            isCalibrating: true, calibrationProgressText: "Calibrando 13/14d", topContributors: contributors,
            compactBatterySeries: (0..<288).map { CompactBatteryPoint(index: $0, level: 100 - $0 % 95) },
            sleepScore: 100, formattedSleepDuration: "11h 59m", hrvLabel: "VFC (RMSSD)", hrvValueMs: 123.456789,
            hrvStatusLabel: longText, restingHRBpm: 123.456789, nocturnalLowestHRBpm: 123.456789,
            respiratoryRateBrpm: 23.456789, wristTempDeltaCelsius: -1.23456789, wristTempCelsius: 36.789,
            radarStatusIsElevated: true, radarConsecutiveNights: 14, radarHeadline: longText,
            radarCells: WatchSyncSnapshot.makeRadarCells(
                hrvLabel: "VFC (RMSSD)", hrvValueMs: 123.456789, nocturnalHRBpm: 123.456789,
                respiratoryRate: 23.456789, wristTempDelta: -1.23456789,
                deviatingMarkers: ["VFC (RMSSD)", "FCR noturna", "Respiração", "Temperatura"]
            ),
            currentStress: 100, averageStress: 100, highestStress: 100, epocActive: true,
            compactStressBlocks: (0..<288).map { CompactStressPoint(index: $0, value: $0 % 101, isWorkout: $0 % 3 == 0) },
            selectedTagIDs: HabitTagDefinition.defaultCatalog.map(\.id),
            hooperCheckIn: HooperCheckIn(fatigue: 7, stress: 7, soreness: 7, sleepQuality: 7),
            journalUpdatedAt: Date(), metricHistories: histories, dailyStrainPercent: 100, oxygenSaturationPercent: 99.99
        )

        let data = try snapshot.encodedJSON()
        print("AuditRegressionTests: WatchSyncSnapshot pior caso = \(data.count) bytes")
        XCTAssertLessThan(data.count, WatchSyncSnapshot.maxPayloadBytes)
        XCTAssertEqual(snapshot.compactStressBlocks.count, WatchSyncSnapshot.maxStressBlocks)
        XCTAssertEqual(snapshot.compactBatterySeries.count, WatchSyncSnapshot.maxBatteryPoints)

        let plist = try PropertyListSerialization.data(
            fromPropertyList: WatchSyncTransport.payload(snapshotData: data), format: .binary, options: 0
        )
        XCTAssertLessThan(plist.count, WatchSyncSnapshot.maxPayloadBytes, "applicationContext também < 32 KB")
    }

    func testLegacySnapshotJSONStillDecodes() throws {
        let legacy = #"{"dayKey":"2025-01-02","generatedAt":757468800,"isMock":false,"batteryLevel":250,"batteryCharged":10,"batteryDrained":5,"confidenceBadge":"Confiança Alta","isCalibrating":false}"#
        let decoded = try WatchSyncSnapshot.decode(from: Data(legacy.utf8))
        XCTAssertEqual(decoded.dayKey, "2025-01-02")
        XCTAssertEqual(decoded.batteryLevel, 100, "Fora da faixa é limitado")
        XCTAssertNil(decoded.metricHistories)
        XCTAssertNil(decoded.oxygenSaturationPercent)
        XCTAssertTrue(decoded.compactStressBlocks.isEmpty)
    }

    /// O mesmo check-in entregue duas vezes (retry do WatchConnectivity) não duplica; um mais antigo é rejeitado.
    func testWatchCheckInIsIdempotent() throws {
        let store = JournalStore(baseURL: tempDir.appendingPathComponent("journal", isDirectory: true))
        let stamp = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 21)))
        let payload = WatchCheckInPayload(
            dayKey: "2026-06-15", selectedTagIDs: ["alcohol", "late_meal", "alcohol"],
            hooperCheckIn: HooperCheckIn(fatigue: 4, stress: 3, soreness: 2, sleepQuality: 5), clientTimestamp: stamp
        )

        XCTAssertTrue(store.applyWatchCheckIn(payload, now: stamp))
        let first = store.entry(for: "2026-06-15")
        XCTAssertTrue(store.applyWatchCheckIn(payload, now: stamp.addingTimeInterval(5)))
        XCTAssertEqual(store.entry(for: "2026-06-15"), first, "Reentrega não muda nada")
        XCTAssertEqual(store.entries.count, 1)
        XCTAssertEqual(first.selectedTagIDs, ["alcohol", "late_meal"], "Tag repetida não duplica")

        var stale = payload
        stale.selectedTagIDs = []
        stale.clientTimestamp = stamp.addingTimeInterval(-60)
        XCTAssertFalse(store.applyWatchCheckIn(stale, now: stamp.addingTimeInterval(10)), "Check-in mais antigo é descartado")
        XCTAssertEqual(store.entry(for: "2026-06-15"), first)
    }

    // MARK: - Formatos

    func testDisplayFormats() {
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: 452), "7h 32m")
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: 5), "0h 05m")
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: -3), "0h 00m")
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalSeconds: .nan), "0h 00m")
        XCTAssertEqual(HistoryEngine.formatValue(97.2, for: .oxygenSaturation), "97%", "SpO2 sem espaço e sem decimal")
        XCTAssertEqual(HistoryEngine.formatValue(452, for: .sleepDuration), "7h 32m")
        XCTAssertEqual(HistoryEngine.formatValue(14.56, for: .respiratoryRate), "14,6 resp/min")
        XCTAssertEqual(HistoryEngine.formatValue(12345, for: .steps), "12.345")
        XCTAssertEqual(DecimalFormat.string(36.456, digits: 2), "36,46")
        XCTAssertEqual(HistoryMetricKind.hrvSdnn.title, "VFC (SDNN)")
        XCTAssertEqual(WatchSyncSnapshot.sdnnLabel, "VFC (SDNN)")
    }

    // MARK: - Apoio

    private func day(_ offset: Int, from base: Date) throws -> Date {
        try XCTUnwrap(calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: base)))
    }

    private func makeCache() -> DailySummaryCache {
        DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("cache", isDirectory: true))
    }

    private func resolver(source: any HealthDataSource, cache: DailySummaryCache?, now: Date) -> BatteryCarryOverResolver {
        BatteryCarryOverResolver(
            source: source, cache: cache, isMock: true,
            targetSleepMinutes: SleepScoreEngine.defaultTargetSleepMinutes, allowAwakeMicroRecharge: false,
            userGoalsMaxHeartRateBpm: nil, now: now, calendar: calendar
        )
    }

    /// O que o `fetchBaselineHistory` antigo deixava no disco: bateria estimada saturada.
    private func crudeBaseline(for date: Date, endLevel: Int) -> DailyBaselineSample {
        DailyBaselineSample(
            dayKey: DayKey.string(for: date, calendar: calendar), date: date,
            totalSleepMinutes: 420, remMinutes: 90, deepMinutes: 60, restingHeartRateBpm: 55,
            sleepHeartRateAvgBpm: 52, hrvSdnAvgMs: 45, respiratoryRateAvg: 14, wristTemperatureCelsius: nil,
            activeEnergyKcal: 450, dailyTrainingLoad: 40, bodyBatteryLeft: endLevel, batteryEndOfDay: endLevel
        )
    }

    /// Cópia do dia sem blocos de 5 min prontos (o motor monta os blocos a partir das amostras).
    private func rebuilt(
        _ raw: RawDayMetrics,
        heartRateSamples: [TimedMetricSample]? = nil,
        hrvSamples: [TimedMetricSample]? = nil,
        metricErrors: [String: String]? = nil
    ) -> RawDayMetrics {
        RawDayMetrics(
            date: raw.date, steps: raw.steps, activeEnergyKcal: raw.activeEnergyKcal,
            basalEnergyKcal: raw.basalEnergyKcal, restingHeartRateBpm: raw.restingHeartRateBpm,
            heartRateSummary: raw.heartRateSummary, heartRateSamples: heartRateSamples ?? raw.heartRateSamples,
            sleepHeartRateAvgBpm: raw.sleepHeartRateAvgBpm, hrvSamples: hrvSamples ?? raw.hrvSamples,
            sleepSummary: raw.sleepSummary, respiratoryRateSummary: raw.respiratoryRateSummary,
            wristTemperatureCelsius: raw.wristTemperatureCelsius, wristTemperatureDate: raw.wristTemperatureDate,
            heartRateRecoveryBpm: raw.heartRateRecoveryBpm, heartRateRecoveryDate: raw.heartRateRecoveryDate,
            workouts: raw.workouts, recentWorkouts: raw.recentWorkouts, metricErrors: metricErrors ?? raw.metricErrors,
            fetchedAt: raw.fetchedAt, fiveMinuteBlocks: [], nightRecovery: raw.nightRecovery,
            biometricProfile: raw.biometricProfile, naps: raw.naps, oxygenSaturationPercent: raw.oxygenSaturationPercent,
            vo2MaxMlKgMin: raw.vo2MaxMlKgMin, leanBodyMassKg: raw.leanBodyMassKg,
            waistCircumferenceCm: raw.waistCircumferenceCm, appleExerciseMinutes: raw.appleExerciseMinutes
        )
    }

    /// Caminhos de todo `Double` não finito dentro de um valor (structs, opcionais, arrays, dicionários).
    private func nonFiniteDoublePaths(in value: Any, path: String = "report") -> [String] {
        if let double = value as? Double {
            return double.isFinite ? [] : [path]
        }
        let mirror = Mirror(reflecting: value)
        if mirror.displayStyle == .optional {
            return mirror.children.first.map { nonFiniteDoublePaths(in: $0.value, path: path) } ?? []
        }
        return mirror.children.enumerated().flatMap { index, child in
            nonFiniteDoublePaths(in: child.value, path: "\(path).\(child.label ?? "[\(index)]")")
        }
    }
}

/// Dias sintéticos do `MockDataSource`, com registro das buscas, falhas por dia e atraso que não para
/// com `Task.cancel()` (como uma query do HealthKit).
final class RecordingSource: HealthDataSource, @unchecked Sendable {
    private let base = MockDataSource()
    private let failingDayKeys: Set<String>
    private let delays: [String: TimeInterval]
    private let lock = NSLock()
    private var fetched: [String] = []
    private var onFetchStart: (@Sendable (String) -> Void)?

    init(failingDayKeys: Set<String> = [], delays: [String: TimeInterval] = [:]) {
        self.failingDayKeys = failingDayKeys
        self.delays = delays
    }

    let isMock = true

    var fetchedDayKeys: [String] {
        lock.lock()
        defer { lock.unlock() }
        return fetched
    }

    func setOnFetchStart(_ handler: (@Sendable (String) -> Void)?) {
        lock.lock()
        onFetchStart = handler
        lock.unlock()
    }

    private func recordFetch(_ key: String) -> (@Sendable (String) -> Void)? {
        lock.lock()
        defer { lock.unlock() }
        fetched.append(key)
        return onFetchStart
    }

    func requestAuthorization() async -> HealthAuthResult { await base.requestAuthorization() }
    func fetchTodaySteps() async -> StepsReadResult { await base.fetchTodaySteps() }

    func fetchRawMetrics(for date: Date) async -> RawDayMetrics {
        let key = DayKey.string(for: date)
        recordFetch(key)?(key)

        if let delay = delays[key], delay > 0 {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                DispatchQueue.global().asyncAfter(deadline: .now() + delay) { continuation.resume() }
            }
        }
        if failingDayKeys.contains(key) {
            return .unavailable(for: date, errorMessage: "Autorização não determinada")
        }
        return await base.fetchRawMetrics(for: date)
    }

    func fetchBaselineHistory(endingAt date: Date, days: Int) async -> [DailyBaselineSample] {
        await base.fetchBaselineHistory(endingAt: date, days: days)
    }

    func fetchWorkouts(for period: ActivityPeriodFilter, referenceDate: Date) async -> (workouts: [RawWorkoutSummary], error: String?) {
        await base.fetchWorkouts(for: period, referenceDate: referenceDate)
    }

    func fetchWorkoutDetail(
        for workout: RawWorkoutSummary,
        allLoadedWorkouts: [RawWorkoutSummary],
        maxHeartRateBpm: Int
    ) async -> WorkoutDetailData {
        await base.fetchWorkoutDetail(for: workout, allLoadedWorkouts: allLoadedWorkouts, maxHeartRateBpm: maxHeartRateBpm)
    }
}

#if canImport(UIKit)
/// Coordenador de Hoje (P0-2) e corrida de navegação entre dias no `AppState`.
final class AuditAppStateRegressionTests: XCTestCase {
    private let calendar = Calendar.current
    private var tempDir: URL!
    private var defaults: UserDefaults!
    private var suiteName = ""

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AuditAppState-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        suiteName = "AuditAppState-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
        // O cache e o diário são gravados em filas próprias, que podem ainda estar terminando: limpeza best-effort do tmp.
        try? FileManager.default.removeItem(at: tempDir)
        try super.tearDownWithError()
    }

    @MainActor
    private func makeState(source: (any HealthDataSource)? = nil) -> AppState {
        AppState(
            persistence: AppPersistence(defaults: defaults),
            summaryCache: DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("cache", isDirectory: true)),
            journalStore: JournalStore(baseURL: tempDir.appendingPathComponent("journal", isDirectory: true)),
            defaults: defaults,
            arguments: ["-useMockData"],
            calendar: calendar,
            mockDataSource: source
        )
    }

    private func day(_ offset: Int, from base: Date) throws -> Date {
        try XCTUnwrap(calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: base)))
    }

    /// Meia-noite com o app aberto em Hoje: avança para o novo dia; num dia passado, fica onde está.
    @MainActor
    func testMidnightRolloverFollowsTodayOnly() throws {
        let state = makeState()
        let today = state.selectedDate
        let tomorrowMorning = try day(1, from: today).addingTimeInterval(60)
        state.handleDayChange(now: tomorrowMorning)
        XCTAssertEqual(state.selectedDate, try day(1, from: today))

        let pastDay = try day(-3, from: today)
        state.selectedDate = pastDay
        state.handleDayChange(now: try day(2, from: today).addingTimeInterval(60))
        XCTAssertEqual(state.selectedDate, pastDay, "Quem está vendo um dia passado não é arrastado")
    }

    /// Hoje vence em `todayTTL` (foreground/troca de aba recalculam); dias passados não vencem.
    @MainActor
    func testTodayResultExpiresButPastDaysDoNot() async throws {
        let state = makeState()
        await state.loadRawMetrics()
        XCTAssertNotNil(state.computedSummary)
        XCTAssertTrue(state.hasFreshLoadedDay(maxAge: AppState.todayTTL))
        XCTAssertFalse(state.hasFreshLoadedDay(maxAge: AppState.todayTTL, now: Date().addingTimeInterval(AppState.todayTTL + 1)))

        state.selectedDate = try day(-2, from: Date())
        await state.loadRawMetrics()
        XCTAssertTrue(state.hasFreshLoadedDay(maxAge: AppState.todayTTL, now: Date().addingTimeInterval(86_400)))
    }

    /// Hoje → D-1 → D-2 → D-3 → Hoje com o D-3 terminando por último: a tela fica em Hoje e sem spinner preso.
    @MainActor
    func testRapidDayNavigationKeepsLatestSelection() async throws {
        let today = calendar.startOfDay(for: Date())
        let d1 = try day(-1, from: today)
        let d2 = try day(-2, from: today)
        let d3 = try day(-3, from: today)
        let source = RecordingSource(delays: [
            DayKey.string(for: d1): 0.2,
            DayKey.string(for: d2): 0.3,
            DayKey.string(for: d3): 2.5
        ])
        let state = makeState(source: source)

        var tasks: [Task<Void, Never>] = []
        for date in [today, d1, d2, d3, today] {
            let started = expectation(description: "busca de \(DayKey.string(for: date)) começou")
            started.assertForOverFulfill = false
            let key = DayKey.string(for: date)
            source.setOnFetchStart { if $0 == key { started.fulfill() } }
            state.selectedDate = date
            state.triggerDayLoad()
            if let task = state.loadDayTask { tasks.append(task) }
            await fulfillment(of: [started], timeout: 10)
        }
        source.setOnFetchStart(nil)
        for task in tasks { await task.value }

        XCTAssertEqual(state.computedSummary?.dayKey, DayKey.string(for: today))
        XCTAssertEqual(state.rawMetrics.map { calendar.startOfDay(for: $0.date) }, today)
        XCTAssertFalse(state.isLoadingRawMetrics, "Spinner nunca fica preso")
    }

    /// Dia passado sem acesso ao Saúde: mostra degradado, mas não grava nada no disco.
    @MainActor
    func testDegradedPastDayIsNotPersisted() async throws {
        let pastDay = try day(-4, from: Date())
        let source = RecordingSource(failingDayKeys: [DayKey.string(for: pastDay)])
        let state = makeState(source: source)
        state.selectedDate = pastDay
        await state.loadRawMetrics()

        let cache = DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("cache", isDirectory: true))
        XCTAssertNil(cache.loadComputedSummary(for: pastDay, isMock: true, calendar: calendar))
        XCTAssertNil(cache.loadBaselineSamples(for: [DayKey.string(for: pastDay)], isMock: true)[DayKey.string(for: pastDay)])
    }

    /// Coach e cards "7 dias" contam exatamente os mesmos treinos.
    func testCoachWeeklyDigestMatchesSevenDayCards() throws {
        let reference = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 10)))
        let workouts = try (0...8).map { daysAgo -> RawWorkoutSummary in
            let start = try day(-daysAgo, from: reference).addingTimeInterval(7 * 3600)
            return RawWorkoutSummary(
                id: UUID(), activityTypeCode: 37, activityName: "Corrida", startDate: start,
                endDate: start.addingTimeInterval(1800), durationSeconds: 1800, activeEnergyKcal: 300,
                distanceMeters: 5000, avgHeartRateBpm: 150, maxHeartRateBpm: 175, hasGPSRoute: false,
                routePointCount: 0, routePoints: [], sourceName: "Apple Watch"
            )
        }
        let windowStart = try XCTUnwrap(ActivityPeriodFilter.days7.windowStart(endingOn: reference, calendar: calendar))
        let cardCount = workouts.filter { $0.startDate >= windowStart }.count
        let digest = WeeklyActivityDigest.build(workouts: workouts, referenceDate: reference, status: .active, calendar: calendar)
        XCTAssertEqual(cardCount, 7)
        XCTAssertEqual(digest.workoutCount, cardCount)
    }

    func testAllEightThemesStillExist() {
        XCTAssertEqual(
            Set(AppThemeMode.allCases.map(\.rawValue)),
            ["light", "darkGray", "megaDark", "eightBit", "pitWall", "solarpunk", "artDeco", "californiaSurf"]
        )
    }
}
#endif
