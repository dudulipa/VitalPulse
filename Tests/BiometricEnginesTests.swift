import Foundation
import XCTest
@testable import VitalPulse

final class BiometricEnginesTests: XCTestCase {
    private var calendar: Calendar!
    private var fixedDay: Date!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        self.calendar = cal
        self.fixedDay = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 0, minute: 0, second: 0))!
    }

    // MARK: - Helpers

    private func makeHistory(days: Int, dailyLoad: Double = 45.0, hrv: Double = 60.0, rhr: Double = 55.0) -> [DailyBaselineSample] {
        stride(from: days, through: 1, by: -1).map { offset in
            let d = calendar.date(byAdding: .day, value: -offset, to: fixedDay)!
            return DailyBaselineSample(
                dayKey: DayKey.string(for: d, calendar: calendar),
                date: d,
                totalSleepMinutes: 460 + (offset % 3) * 15,
                remMinutes: 95,
                deepMinutes: 75,
                restingHeartRateBpm: rhr + Double(offset % 3) - 1.0,
                sleepHeartRateAvgBpm: rhr - 3.0,
                hrvSdnAvgMs: hrv + Double(offset % 5) * 2.0 - 4.0,
                respiratoryRateAvg: 14.2,
                wristTemperatureCelsius: 36.45,
                activeEnergyKcal: 500.0,
                dailyTrainingLoad: dailyLoad
            )
        }
    }

    private func makeRawMetrics(
        sleepMinutes: Int = 480,
        remMinutes: Int = 110,
        coreMinutes: Int = 285,
        deepMinutes: Int = 85,
        awakeMinutes: Int = 12,
        rhr: Double? = 54.0,
        sleepHR: Double? = 50.0,
        hrvSamples: [TimedMetricSample] = [],
        heartRateSamples: [TimedMetricSample] = [],
        workouts: [RawWorkoutSummary] = [],
        activeEnergyKcal: Double? = 500.0
    ) -> RawDayMetrics {
        let bedStart = sleepMinutes > 0 ? fixedDay : nil
        let wakeEnd = sleepMinutes > 0 ? fixedDay.addingTimeInterval(Double(sleepMinutes) * 60.0) : nil
        let sleep = RawSleepSummary(
            totalAsleepMinutes: sleepMinutes,
            remMinutes: remMinutes,
            coreMinutes: coreMinutes,
            deepMinutes: deepMinutes,
            unspecifiedMinutes: 0,
            awakeMinutes: awakeMinutes,
            inBedMinutes: sleepMinutes + awakeMinutes,
            bedtimeStart: bedStart,
            wakeTimeEnd: wakeEnd,
            selectedSourceDescription: sleepMinutes > 0 ? "Apple Watch (prioritário)" : "Sem registros na janela",
            rawSampleCount: sleepMinutes > 0 ? 20 : 0
        )

        return RawDayMetrics(
            date: fixedDay,
            steps: 7000,
            activeEnergyKcal: activeEnergyKcal,
            basalEnergyKcal: 1700.0,
            restingHeartRateBpm: rhr,
            heartRateSummary: .empty,
            heartRateSamples: heartRateSamples,
            sleepHeartRateAvgBpm: sleepHR,
            hrvSamples: hrvSamples,
            sleepSummary: sleep,
            respiratoryRateSummary: MetricRangeSummary(avg: 14.2, min: 13.0, max: 15.5, sampleCount: 20),
            wristTemperatureCelsius: 36.45,
            wristTemperatureDate: wakeEnd,
            heartRateRecoveryBpm: 32.0,
            heartRateRecoveryDate: fixedDay.addingTimeInterval(10 * 3600),
            workouts: workouts,
            recentWorkouts: workouts,
            metricErrors: [:],
            fetchedAt: fixedDay.addingTimeInterval(20 * 3600)
        )
    }

    // MARK: - 1. BaselineEngine Tests

    func testBaselineCalibrationStatesAndNormalBounds() {
        let raw = makeRawMetrics(
            hrvSamples: [TimedMetricSample(value: 66.0, date: fixedDay.addingTimeInterval(8 * 3600), sourceName: "Watch")]
        )

        // < 7 dias -> .calibrating com fallback populacional
        let calibratingReport = BaselineEngine.compute(
            rawMetrics: raw,
            todayDailyLoad: 45.0,
            history: makeHistory(days: 4),
            calendar: calendar
        )
        XCTAssertEqual(calibratingReport.calibrationStatus, .calibrating(daysCollected: 4, targetDays: 7))
        XCTAssertTrue(calibratingReport.hrvSdnnMs.usedPopulationFallback)
        XCTAssertEqual(calibratingReport.hrvSdnnMs.lowerBound, 35.0)
        XCTAssertEqual(calibratingReport.hrvSdnnMs.upperBound, 85.0)

        // 7..13 dias -> .provisional com baseline pessoal
        let provisionalReport = BaselineEngine.compute(
            rawMetrics: raw,
            todayDailyLoad: 45.0,
            history: makeHistory(days: 10),
            calendar: calendar
        )
        XCTAssertEqual(provisionalReport.calibrationStatus, .provisional(daysCollected: 10, targetDays: 14))
        XCTAssertFalse(provisionalReport.hrvSdnnMs.usedPopulationFallback)
        XCTAssertNotNil(provisionalReport.hrvSdnnMs.mean)
        XCTAssertNotNil(provisionalReport.hrvSdnnMs.lowerBound)
        XCTAssertNotNil(provisionalReport.hrvSdnnMs.upperBound)
        XCTAssertLessThan(provisionalReport.hrvSdnnMs.lowerBound!, provisionalReport.hrvSdnnMs.upperBound!)

        // >= 14 dias -> .calibrated
        let calibratedReport = BaselineEngine.compute(
            rawMetrics: raw,
            todayDailyLoad: 45.0,
            history: makeHistory(days: 20),
            calendar: calendar
        )
        XCTAssertEqual(calibratedReport.calibrationStatus, .calibrated(daysCollected: 20))
        XCTAssertEqual(calibratedReport.validHistoryDays, 20)
        XCTAssertFalse(calibratedReport.restingHeartRateBpm.usedPopulationFallback)
    }

    // MARK: - 2. SleepScoreEngine Tests

    func testSleepScoreIdealPoorAndMissing() {
        let history = makeHistory(days: 20, hrv: 60.0, rhr: 55.0)

        // Sono ideal: 8h (480 min), REM 110 + Deep 85 = 195 min (40.6%), apenas 12 min acordado, FC sono 49, VFC 72
        let idealRaw = makeRawMetrics(
            sleepMinutes: 480,
            remMinutes: 110,
            coreMinutes: 285,
            deepMinutes: 85,
            awakeMinutes: 12,
            rhr: 53.0,
            sleepHR: 49.0,
            hrvSamples: [TimedMetricSample(value: 72.0, date: fixedDay.addingTimeInterval(6 * 3600), sourceName: "Watch")]
        )
        let idealBaselines = BaselineEngine.compute(rawMetrics: idealRaw, todayDailyLoad: 30, history: history, calendar: calendar)
        let idealSleep = SleepScoreEngine.compute(rawMetrics: idealRaw, baselines: idealBaselines)
        XCTAssertNotNil(idealSleep.score)
        XCTAssertGreaterThanOrEqual(idealSleep.score!, 88)

        // Sono curto e fragmentado: 4h (240 min), REM 25 + Deep 20, 70 min acordado, FC sono alta 64, VFC baixa 32
        let poorRaw = makeRawMetrics(
            sleepMinutes: 240,
            remMinutes: 25,
            coreMinutes: 195,
            deepMinutes: 20,
            awakeMinutes: 70,
            rhr: 65.0,
            sleepHR: 64.0,
            hrvSamples: [TimedMetricSample(value: 32.0, date: fixedDay.addingTimeInterval(6 * 3600), sourceName: "Watch")]
        )
        let poorBaselines = BaselineEngine.compute(rawMetrics: poorRaw, todayDailyLoad: 30, history: history, calendar: calendar)
        let poorSleep = SleepScoreEngine.compute(rawMetrics: poorRaw, baselines: poorBaselines)
        XCTAssertNotNil(poorSleep.score)
        XCTAssertLessThanOrEqual(poorSleep.score!, 55)
        XCTAssertGreaterThan(idealSleep.score!, poorSleep.score!)

        // Sem dados de sono -> nil
        let noSleepRaw = makeRawMetrics(sleepMinutes: 0, remMinutes: 0, coreMinutes: 0, deepMinutes: 0, awakeMinutes: 0)
        let noSleepBaselines = BaselineEngine.compute(rawMetrics: noSleepRaw, todayDailyLoad: 0, history: history, calendar: calendar)
        let noSleepResult = SleepScoreEngine.compute(rawMetrics: noSleepRaw, baselines: noSleepBaselines)
        XCTAssertNil(noSleepResult.score)
        XCTAssertEqual(noSleepResult.statusLabel, "Sem dados de sono")
    }

    // MARK: - 3. FatigueEngine Tests

    func testFatigueDeterministicEMA7Days() {
        // Verifica fórmula exata EMA (alpha = 0.25)
        let loads = [0.0, 0.0, 0.0, 100.0]
        let (atl, _) = FatigueEngine.computeEMA(loads: loads)
        XCTAssertEqual(atl, 25.0, accuracy: 0.0001)

        // Semana de carga zero
        let zeroHistory = makeHistory(days: 14, dailyLoad: 0.0)
        let zeroRaw = makeRawMetrics(workouts: [], activeEnergyKcal: 0.0)
        let zeroFatigue = FatigueEngine.compute(rawMetrics: zeroRaw, history: zeroHistory, calendar: calendar)
        XCTAssertEqual(zeroFatigue.dailyLoad, 0.0, accuracy: 0.001)
        XCTAssertEqual(zeroFatigue.atl7d, 0.0, accuracy: 0.001)
        XCTAssertEqual(zeroFatigue.level, .light)

        // Semana intensa
        let intenseHistory = makeHistory(days: 14, dailyLoad: 95.0)
        let hardWorkout = RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: fixedDay.addingTimeInterval(7 * 3600),
            endDate: fixedDay.addingTimeInterval(8 * 3600),
            durationSeconds: 3600,
            activeEnergyKcal: 780,
            distanceMeters: 12000,
            avgHeartRateBpm: 168,
            maxHeartRateBpm: 184,
            hasGPSRoute: true,
            routePointCount: 100,
            routePoints: [],
            sourceName: "Watch"
        )
        let intenseRaw = makeRawMetrics(workouts: [hardWorkout], activeEnergyKcal: 950.0)
        let intenseFatigue = FatigueEngine.compute(rawMetrics: intenseRaw, history: intenseHistory, calendar: calendar)
        XCTAssertGreaterThanOrEqual(intenseFatigue.atl7d, 85.0)
        XCTAssertEqual(intenseFatigue.level, .overload)
    }

    // MARK: - 4. StressEngine Tests

    func testStressWorkoutExclusionHRVModulationInterpolationAndNoData() throws {
        let history = makeHistory(days: 20, hrv: 60.0, rhr: 55.0)

        // Treino das 07:30 às 08:30 (blocos 15 e 16)
        let workout = RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: fixedDay.addingTimeInterval(7.5 * 3600),
            endDate: fixedDay.addingTimeInterval(8.5 * 3600),
            durationSeconds: 3600,
            activeEnergyKcal: 500,
            distanceMeters: 8000,
            avgHeartRateBpm: 155,
            maxHeartRateBpm: 175,
            hasGPSRoute: false,
            routePointCount: 0,
            routePoints: [],
            sourceName: "Watch"
        )

        var hrSamples: [TimedMetricSample] = []
        func addHR(block: Int, bpm: Double) {
            let t = fixedDay.addingTimeInterval(Double(block) * 1800.0 + 900.0)
            hrSamples.append(TimedMetricSample(value: bpm, date: t, sourceName: "Watch"))
        }

        // Blocos 15 e 16 durante treino (mesmo com FC alta, devem ser .workout)
        addHR(block: 15, bpm: 160)
        addHR(block: 16, bpm: 165)

        // Blocos 18 (09:00) e 20 (10:00) com mesma FC = 75 bpm:
        // Bloco 18 terá VFC alta (90 ms -> reduz stress), Bloco 22 (11:00) terá VFC baixa (30 ms -> aumenta stress)
        addHR(block: 18, bpm: 75)
        // Dentro do bloco 18/19: adiciona amostras a 09:20 e 09:35 (lacuna curta de 10 min = 2 blocos de 5 min -> .interpolated!)
        hrSamples.append(TimedMetricSample(value: 75, date: fixedDay.addingTimeInterval(9 * 3600 + 20 * 60), sourceName: "Watch"))
        hrSamples.append(TimedMetricSample(value: 75, date: fixedDay.addingTimeInterval(9 * 3600 + 35 * 60), sourceName: "Watch"))
        addHR(block: 20, bpm: 75)
        addHR(block: 22, bpm: 75)

        // Blocos 28, 29, 30 (14:00–15:30) SEM amostras (lacuna >= 60 min) cercados por 27 e 31 -> .noData!
        addHR(block: 27, bpm: 70)
        addHR(block: 31, bpm: 70)

        let hrvHigh = TimedMetricSample(value: 90.0, date: fixedDay.addingTimeInterval(9 * 3600 + 900), sourceName: "Watch")
        let hrvLow = TimedMetricSample(value: 30.0, date: fixedDay.addingTimeInterval(11 * 3600 + 900), sourceName: "Watch")

        let raw = makeRawMetrics(
            rhr: 55.0,
            hrvSamples: [hrvHigh, hrvLow],
            heartRateSamples: hrSamples,
            workouts: [workout]
        )
        let baselines = BaselineEngine.compute(rawMetrics: raw, todayDailyLoad: 50, history: history, calendar: calendar)
        // Passa 'now' no dia seguinte para avaliar todos os 48 blocos do dia fixo
        let nextDayNow = calendar.date(byAdding: .day, value: 1, to: fixedDay)!
        let stress = StressEngine.compute(rawMetrics: raw, baselines: baselines, now: nextDayNow, calendar: calendar)

        XCTAssertEqual(stress.blocks.count, 48)

        // 1. Exclusão de treino
        XCTAssertEqual(stress.blocks[15].state, .workout)
        XCTAssertNil(stress.blocks[15].value)
        XCTAssertEqual(stress.blocks[16].state, .workout)
        XCTAssertNil(stress.blocks[16].value)

        // 2. Modulação por VFC (SDNN): bloco 18 (VFC alta) deve ter stress menor que bloco 22 (VFC baixa) com mesma FC
        let stressWithHighHRV = try XCTUnwrap(stress.blocks[18].value)
        let stressWithLowHRV = try XCTUnwrap(stress.blocks[22].value)
        XCTAssertLessThan(stressWithHighHRV, stressWithLowHRV)

        // 3. Lacuna curta <= 15 min (blocos de 5 min entre 09:20 e 09:35) é interpolada linearmente;
        //    lacunas longas >= 20 min permanecem .noData sem pontes falsas.
        let interp5mBlocks = stress.fiveMinuteBlocks.filter { $0.state == .interpolated }
        XCTAssertFalse(interp5mBlocks.isEmpty, "Lacuna curta <= 15 min (<= 3 blocos de 5 min) deve ser interpolada")

        // 4. Lacuna >= 60 min (blocos 28, 29, 30) permanece .noData ("Sem dados") com value == nil
        for idx in [28, 29, 30] {
            XCTAssertEqual(stress.blocks[idx].state, .noData)
            XCTAssertNil(stress.blocks[idx].value)
        }
    }

    // MARK: - 5. BodyBatteryEngine Tests

    func testBodyBatteryClampingAtExtremesAndConsistency() {
        let history = makeHistory(days: 20, hrv: 55.0, rhr: 58.0)
        let nextDayNow = calendar.date(byAdding: .day, value: 1, to: fixedDay)!

        // Cenário 1: Descanso máximo -> clamped em 100
        var calmHR: [TimedMetricSample] = []
        for b in 0..<48 {
            calmHR.append(TimedMetricSample(value: 52.0, date: fixedDay.addingTimeInterval(Double(b) * 1800 + 600), sourceName: "Watch"))
        }
        let maxRestRaw = makeRawMetrics(
            sleepMinutes: 510,
            remMinutes: 110,
            coreMinutes: 300,
            deepMinutes: 100,
            awakeMinutes: 5,
            rhr: 50.0,
            sleepHR: 47.0,
            hrvSamples: [TimedMetricSample(value: 95.0, date: fixedDay.addingTimeInterval(7 * 3600), sourceName: "Watch")],
            heartRateSamples: calmHR,
            workouts: [],
            activeEnergyKcal: 150.0
        )
        let maxRestSummary = BiometricPipeline.compute(
            rawMetrics: maxRestRaw,
            history: history,
            previousDayEndingBattery: 95,
            isMock: false,
            now: nextDayNow,
            calendar: calendar
        )
        // Na Bateria Corporal v2 (escala 5...100), o sono satura no teto 100 e a rotina acordada
        // drena de forma realista ao longo de 15h 30m (com micro-recarga desligada por padrão).
        XCTAssertEqual(maxRestSummary.bodyBattery.timeline.map(\.level).max(), 100)
        XCTAssertGreaterThan(maxRestSummary.bodyBattery.left, 50)
        XCTAssertLessThanOrEqual(maxRestSummary.bodyBattery.left, 100)
        XCTAssertGreaterThan(maxRestSummary.bodyBattery.charged, 0)
        XCTAssertTrue(maxRestSummary.bodyBattery.timeline.allSatisfy { $0.level >= 5 && $0.level <= 100 })

        // Cenário 2: Exaustão máxima -> clamped no piso estrito 5
        var highStressHR: [TimedMetricSample] = []
        for b in 0..<48 {
            highStressHR.append(TimedMetricSample(value: 115.0, date: fixedDay.addingTimeInterval(Double(b) * 1800 + 600), sourceName: "Watch"))
        }
        let exhaustionWorkout = RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: fixedDay.addingTimeInterval(8 * 3600),
            endDate: fixedDay.addingTimeInterval(10 * 3600),
            durationSeconds: 7200,
            activeEnergyKcal: 1400,
            distanceMeters: 21000,
            avgHeartRateBpm: 175,
            maxHeartRateBpm: 190,
            hasGPSRoute: true,
            routePointCount: 200,
            routePoints: [],
            sourceName: "Watch"
        )
        let exhaustionRaw = makeRawMetrics(
            sleepMinutes: 0,
            remMinutes: 0,
            coreMinutes: 0,
            deepMinutes: 0,
            awakeMinutes: 0,
            rhr: 68.0,
            sleepHR: nil,
            hrvSamples: [TimedMetricSample(value: 20.0, date: fixedDay.addingTimeInterval(12 * 3600), sourceName: "Watch")],
            heartRateSamples: highStressHR,
            workouts: [exhaustionWorkout],
            activeEnergyKcal: 1800.0
        )
        let exhaustionSummary = BiometricPipeline.compute(
            rawMetrics: exhaustionRaw,
            history: history,
            previousDayEndingBattery: 10,
            isMock: false,
            now: nextDayNow,
            calendar: calendar
        )
        XCTAssertEqual(exhaustionSummary.bodyBattery.left, 5)
        XCTAssertGreaterThan(exhaustionSummary.bodyBattery.drained, 0)
        XCTAssertTrue(exhaustionSummary.bodyBattery.timeline.allSatisfy { $0.level >= 5 && $0.level <= 100 })
    }

    func testBodyBatterySequentialCeilingSaturationPreventsArtificialJumpTo100() throws {
        // Regressão: dia começa em 95, sono 00:00–07:00 satura no teto 100 durante a madrugada
        // seguido de drenagem diurna + treino forte à tarde -> termina bem abaixo de 100
        // e sem salto vertical no último ponto da timeline.
        let history = makeHistory(days: 20, hrv: 60.0, rhr: 55.0)
        let sleepStart = fixedDay!
        let sleepEnd = fixedDay.addingTimeInterval(7 * 3600) // 00:00–07:00
        let workoutStart = fixedDay.addingTimeInterval(14 * 3600) // 14:00
        let workoutEnd = fixedDay.addingTimeInterval(16 * 3600)   // 16:00

        let afternoonWorkout = RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: workoutStart,
            endDate: workoutEnd,
            durationSeconds: 7200,
            activeEnergyKcal: 800,
            distanceMeters: 15000,
            avgHeartRateBpm: 162,
            maxHeartRateBpm: 180,
            hasGPSRoute: true,
            routePointCount: 100,
            routePoints: [],
            sourceName: "Watch"
        )

        let raw = makeRawMetrics(
            sleepMinutes: 420,
            remMinutes: 100,
            coreMinutes: 240,
            deepMinutes: 80,
            awakeMinutes: 10,
            rhr: 55.0,
            sleepHR: 51.0,
            hrvSamples: [],
            heartRateSamples: [],
            workouts: [afternoonWorkout],
            activeEnergyKcal: 800.0
        )

        let baselines = BaselineEngine.compute(
            rawMetrics: raw,
            todayDailyLoad: 100.0,
            history: history,
            calendar: calendar
        )
        let sleepScore = SleepScoreResult(
            score: 95,
            durationScore: 95,
            architectureScore: 95,
            efficiencyScore: 95,
            recoveryScore: 95,
            targetSleepMinutes: 480,
            totalAsleepMinutes: 420,
            statusLabel: "Excelente",
            inputsBreakdown: []
        )
        let fatigue = FatigueResult(
            dailyLoad: 100.0,
            atl7d: 55.0,
            ctl28d: 50.0,
            acwr: 1.1,
            level: .high,
            inputsBreakdown: []
        )

        let blocks: [StressBlock] = (0..<36).map { idx in
            let start = fixedDay.addingTimeInterval(Double(idx) * 1800.0)
            let end = start.addingTimeInterval(1800.0)
            let isWorkout = (idx >= 28 && idx < 32)
            return StressBlock(
                id: idx,
                startDate: start,
                endDate: end,
                value: nil,
                state: isWorkout ? .workout : .noData,
                avgHeartRateBpm: nil,
                hrvModulationDelta: nil
            )
        }
        let stress = StressDayResult(
            blocks: blocks,
            lowest: nil,
            current: nil,
            highest: nil,
            average: nil,
            measuredBlockCount: 0,
            interpolatedBlockCount: 0,
            workoutBlockCount: 4,
            noDataBlockCount: 32,
            hrvSamplesUsedCount: 0,
            inputsBreakdown: []
        )

        let battery = BodyBatteryEngine.compute(
            rawMetrics: raw,
            baselines: baselines,
            sleepScore: sleepScore,
            fatigue: fatigue,
            stress: stress,
            previousDayEndingLevel: 95,
            calendar: calendar
        )

        XCTAssertEqual(battery.startLevel, 95)
        XCTAssertLessThan(battery.left, 70, "Saldo final deve respeitar saturação no teto 100 durante o sono e drenar à tarde")
        XCTAssertGreaterThanOrEqual(battery.left, 5)
        XCTAssertNotEqual(battery.left, 100)
        XCTAssertEqual(battery.charged, 5, "Apenas a recarga efetivamente aplicada (95 -> 100) deve ser contabilizada")
        XCTAssertGreaterThan(battery.drained, 30)

        let lastPoint = try XCTUnwrap(battery.timeline.last)
        let secondToLastPoint = try XCTUnwrap(battery.timeline.dropLast().last)
        XCTAssertEqual(lastPoint.level, battery.left, "bodyBattery.left deve ser exatamente igual ao último ponto da timeline")
        XCTAssertLessThanOrEqual(lastPoint.level, secondToLastPoint.level, "Último bloco não pode apresentar salto vertical artificial para 100")

        // Verifica saturação no teto 100 durante o sono (00:00–07:00 = bloco 83 de 5 min)
        let sleepEndPoint = try XCTUnwrap(battery.timeline.first(where: { $0.id == 83 }))
        XCTAssertEqual(sleepEndPoint.level, 100)
        XCTAssertGreaterThanOrEqual(sleepEnd.timeIntervalSince(sleepStart), 7 * 3600)

        // Com allowAwakeMicroRecharge == false (padrão), nenhum bloco diurno aumenta a bateria
        let daytimeBlocks = battery.timeline.filter { $0.id >= 84 }
        XCTAssertTrue(
            daytimeBlocks.allSatisfy { $0.delta <= 0.0 },
            "No modo padrão, nenhum bloco acordado pode aumentar a bateria"
        )
    }

    // MARK: - 6. DailySummaryCache Tests

    func testDailySummaryCachePersistenceModeIsolationAndClear() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseCacheTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let cache = DailySummaryCache(baseDirectory: tempDir)
        let referenceNow = calendar.date(byAdding: .day, value: 2, to: fixedDay)! // fixedDay é passado fechado
        let history = makeHistory(days: 15)

        // Salva baselines apenas no modo REAL
        cache.saveBaselineSamples(history, isMock: false, referenceNow: referenceNow, calendar: calendar)
        let keys = history.map(\.dayKey)
        let loadedReal = cache.loadBaselineSamples(for: keys, isMock: false)
        let loadedMock = cache.loadBaselineSamples(for: keys, isMock: true)
        XCTAssertEqual(loadedReal.count, history.count)
        XCTAssertEqual(loadedMock.count, 0, "Cache real não pode vazar para o modo mock")

        // Salva resumo computado no modo MOCK e valida isolamento + leitura
        let raw = makeRawMetrics()
        let mockSummary = BiometricPipeline.compute(
            rawMetrics: raw,
            history: history,
            previousDayEndingBattery: 60,
            isMock: true,
            now: referenceNow,
            calendar: calendar
        )
        cache.saveComputedSummary(mockSummary, referenceNow: referenceNow, calendar: calendar)

        let readMock = cache.loadComputedSummary(for: fixedDay, isMock: true, referenceNow: referenceNow, calendar: calendar)
        let readReal = cache.loadComputedSummary(for: fixedDay, isMock: false, referenceNow: referenceNow, calendar: calendar)
        XCTAssertEqual(readMock, mockSummary)
        XCTAssertNil(readReal, "Resumo mock não pode ser retornado no modo real")

        // Dia de hoje nunca é retornado do cache como dia fechado
        let readAsToday = cache.loadComputedSummary(for: fixedDay, isMock: true, referenceNow: fixedDay, calendar: calendar)
        XCTAssertNil(readAsToday)

        // Limpeza apaga tudo
        cache.clearAll()
        XCTAssertEqual(cache.loadBaselineSamples(for: keys, isMock: false).count, 0)
        XCTAssertNil(cache.loadComputedSummary(for: fixedDay, isMock: true, referenceNow: referenceNow, calendar: calendar))
    }
}
