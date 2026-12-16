import Foundation
import XCTest
@testable import VitalPulse

final class BodyBatteryV2Tests: XCTestCase {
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

    private func makeHistory(
        days: Int,
        sdnnMs: Double? = 60.0,
        sdnnSpread: Double = 4.0,
        rmssdMs: Double? = nil,
        rmssdSpread: Double = 4.0,
        rhrNight: Double = 55.0,
        rhrSpread: Double = 2.0
    ) -> [DailyBaselineSample] {
        stride(from: days, through: 1, by: -1).map { offset in
            let d = calendar.date(byAdding: .day, value: -offset, to: fixedDay)!
            let wave = Double((offset % 3) - 1) // -1, 0, +1
            let daySDNN = sdnnMs.map { max(15.0, $0 + wave * sdnnSpread) }
            let dayRMSSD = rmssdMs.map { max(15.0, $0 + wave * rmssdSpread) }
            let dayRHR = max(40.0, rhrNight + wave * rhrSpread)

            return DailyBaselineSample(
                dayKey: DayKey.string(for: d, calendar: calendar),
                date: d,
                totalSleepMinutes: 460,
                remMinutes: 95,
                deepMinutes: 80,
                restingHeartRateBpm: dayRHR + 2.0,
                sleepHeartRateAvgBpm: dayRHR + 1.0,
                hrvSdnAvgMs: daySDNN,
                respiratoryRateAvg: 14.0,
                wristTemperatureCelsius: 36.4,
                activeEnergyKcal: 450.0,
                dailyTrainingLoad: 40.0,
                bodyBatteryLeft: 45,
                nightLnSDNN: daySDNN.map { log($0) },
                nightLnRMSSD: dayRMSSD.map { log($0) },
                nightLowest30mHRBpm: dayRHR,
                sleepEfficiency: 0.92,
                batteryEndOfDay: 45
            )
        }
    }

    private func makeDayBlocks(
        sleepBlockCount: Int,
        builder: (Int, Date, Date) -> (hr: Double?, steps: Int, isWorkout: Bool)
    ) -> [FiveMinuteActivityBlock] {
        (0..<288).map { idx in
            let start = fixedDay.addingTimeInterval(Double(idx) * 300.0)
            let end = start.addingTimeInterval(300.0)
            if idx < sleepBlockCount {
                return FiveMinuteActivityBlock(
                    index: idx,
                    startDate: start,
                    endDate: end,
                    avgHeartRateBpm: 50.0,
                    steps: 0,
                    isSleep: true,
                    isWorkout: false
                )
            }
            let spec = builder(idx, start, end)
            return FiveMinuteActivityBlock(
                index: idx,
                startDate: start,
                endDate: end,
                avgHeartRateBpm: spec.hr,
                steps: spec.steps,
                isSleep: false,
                isWorkout: spec.isWorkout
            )
        }
    }

    private func makeRawDay(
        night: NightRecoveryMetrics,
        blocks: [FiveMinuteActivityBlock],
        profile: BiometricProfile = BiometricProfile(biologicalSex: .male, ageYears: 30, maxHeartRateBpm: 190)
    ) -> RawDayMetrics {
        let sleepMinutes = Int((night.hoursSlept * 60.0).rounded())
        let awakeMinutes = night.sleepEfficiency > 0 && night.sleepEfficiency < 1.0
            ? Int((Double(sleepMinutes) * (1.0 - night.sleepEfficiency) / night.sleepEfficiency).rounded())
            : 0
        let bedStart: Date? = sleepMinutes > 0 ? fixedDay : nil
        let wakeEnd: Date? = sleepMinutes > 0 ? fixedDay.addingTimeInterval(Double(sleepMinutes) * 60.0) : nil

        let sleepSummary = RawSleepSummary(
            totalAsleepMinutes: sleepMinutes,
            remMinutes: sleepMinutes / 4,
            coreMinutes: sleepMinutes / 2,
            deepMinutes: sleepMinutes / 4,
            unspecifiedMinutes: 0,
            awakeMinutes: awakeMinutes,
            inBedMinutes: sleepMinutes + awakeMinutes + 40, // inBed inflado propositalmente para testar isolamento
            bedtimeStart: bedStart,
            wakeTimeEnd: wakeEnd,
            selectedSourceDescription: "Apple Watch (prioritário)",
            rawSampleCount: sleepMinutes > 0 ? 20 : 0
        )

        return RawDayMetrics(
            date: fixedDay,
            steps: blocks.reduce(0) { $0 + $1.steps },
            activeEnergyKcal: 450.0,
            basalEnergyKcal: 1700.0,
            restingHeartRateBpm: night.nightLowest30mHRBpm ?? 55.0,
            heartRateSummary: .empty,
            heartRateSamples: [],
            sleepHeartRateAvgBpm: night.nightLowest30mHRBpm,
            hrvSamples: [],
            sleepSummary: sleepSummary,
            respiratoryRateSummary: .empty,
            wristTemperatureCelsius: 36.4,
            wristTemperatureDate: wakeEnd,
            heartRateRecoveryBpm: nil,
            heartRateRecoveryDate: nil,
            workouts: [],
            recentWorkouts: [],
            metricErrors: [:],
            fetchedAt: fixedDay.addingTimeInterval(24 * 3600),
            fiveMinuteBlocks: blocks,
            nightRecovery: night,
            biometricProfile: profile
        )
    }

    private func computeBattery(
        raw: RawDayMetrics,
        history: [DailyBaselineSample],
        previousDayEndingLevel: Int?,
        allowAwakeMicroRecharge: Bool = false,
        targetSleepMinutes: Int = 480
    ) -> BodyBatteryResult {
        let summary = BiometricPipeline.compute(
            rawMetrics: raw,
            history: history,
            previousDayEndingBattery: previousDayEndingLevel,
            isMock: false,
            targetSleepMinutes: targetSleepMinutes,
            allowAwakeMicroRecharge: allowAwakeMicroRecharge,
            now: fixedDay.addingTimeInterval(24 * 3600),
            calendar: calendar
        )
        return summary.bodyBattery
    }

    // MARK: - Cenário 1: Noite boa + dia calmo -> acorda > 85 e drena realisticamente ao longo de 16h

    func testScenario1GoodNightAndCalmDayWakesAbove85AndDrainsRealistically() throws {
        // Histórico 60d: SDNN ~60 ms, RHR noturna ~55 bpm
        let history = makeHistory(days: 60, sdnnMs: 60.0, sdnnSpread: 5.0, rhrNight: 55.0, rhrSpread: 2.0)

        // Noite boa: 8h (96 blocos de 5 min), eficiência ~95%, HRV acima da base (80 ms), RHR abaixo (50 bpm)
        let goodNight = NightRecoveryMetrics(
            nightLnSDNN: log(80.0),
            nightSDNNMedianMs: 80.0,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: 50.0,
            hoursSlept: 8.0,
            sleepEfficiency: 0.95
        )
        // 8h sono (blocos 0..<96) + 16h dia calmo normal (FC 67 bpm > rhrBase+8, passos 40 -> custo basal -0.20/bloco)
        let blocks = makeDayBlocks(sleepBlockCount: 96) { _, _, _ in
            (hr: 67.0, steps: 40, isWorkout: false)
        }
        let raw = makeRawDay(night: goodNight, blocks: blocks)

        let battery = computeBattery(
            raw: raw,
            history: history,
            previousDayEndingLevel: 25,
            allowAwakeMicroRecharge: false
        )

        let wakePoint = try XCTUnwrap(battery.timeline.first(where: { $0.id == 95 }))
        XCTAssertGreaterThan(wakePoint.level, 85, "Noite boa deve acordar com bateria > 85 (obtido: \(wakePoint.level))")
        XCTAssertEqual(battery.hrvSourceUsed, "VFC (SDNN)")
        XCTAssertFalse(battery.isCalibrating)
        XCTAssertGreaterThan(battery.zHRV ?? -99, 0.0)
        XCTAssertGreaterThan(battery.zRHR ?? -99, 0.0)
        XCTAssertGreaterThan(battery.recoveryFactorQ ?? 0.0, 0.70)

        // Ao longo de 16h acordado no modelo Stock-and-Flow (k_basal = 1.6 pts/h + circadiano), drena realisticamente ~24–42 pts
        let daytimeDrop = wakePoint.level - battery.left
        XCTAssertGreaterThanOrEqual(daytimeDrop, 22)
        XCTAssertLessThanOrEqual(daytimeDrop, 44)
        XCTAssertEqual(battery.left, battery.timeline.last?.level)
    }

    // MARK: - Cenário 2: Noite ruim + treino forte (~TRIMP 100) -> acorda < 60, treino ~20-25 pts, termina 5-25

    func testScenario2BadNightAndStrongWorkoutDrains20To25PtsAndEndsLow() throws {
        let history = makeHistory(days: 60, sdnnMs: 65.0, sdnnSpread: 5.0, rhrNight: 54.0, rhrSpread: 2.0)

        // Noite ruim: 5h (60 blocos), eficiência 78%, HRV abaixo da base (42 ms), RHR +5 bpm (59 bpm)
        let badNight = NightRecoveryMetrics(
            nightLnSDNN: log(42.0),
            nightSDNNMedianMs: 42.0,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: 59.0,
            hoursSlept: 5.0,
            sleepEfficiency: 0.78
        )

        // 5h sono (0..<60), treino forte 60 min (blocos 96..<108, FC 149 bpm -> TRIMP ~100), restante dia basal
        let blocks = makeDayBlocks(sleepBlockCount: 60) { idx, _, _ in
            if idx >= 96 && idx < 108 {
                return (hr: 149.0, steps: 650, isWorkout: true)
            }
            return (hr: 68.0, steps: 35, isWorkout: false)
        }
        let raw = makeRawDay(
            night: badNight,
            blocks: blocks,
            profile: BiometricProfile(biologicalSex: .male, ageYears: 30, maxHeartRateBpm: 190)
        )

        let battery = computeBattery(
            raw: raw,
            history: history,
            previousDayEndingLevel: 20,
            allowAwakeMicroRecharge: false
        )

        let wakePoint = try XCTUnwrap(battery.timeline.first(where: { $0.id == 59 }))
        XCTAssertLessThan(wakePoint.level, 60, "Noite ruim partindo de 20 deve acordar < 60 (obtido: \(wakePoint.level))")

        // Verifica TRIMP do treino (~100) e drenagem do treino (~20-25 pts)
        XCTAssertGreaterThan(battery.dailyTRIMP, 85.0)
        XCTAssertLessThan(battery.dailyTRIMP, 125.0)
        let beforeWorkout = try XCTUnwrap(battery.timeline.first(where: { $0.id == 95 }))
        let afterWorkout = try XCTUnwrap(battery.timeline.first(where: { $0.id == 107 }))
        let workoutDrop = beforeWorkout.level - afterWorkout.level
        XCTAssertGreaterThanOrEqual(workoutDrop, 15, "Treino forte (~TRIMP 100) deve drenar significativamente mesmo perto da saturação inferior (obtido: \(workoutDrop))")
        XCTAssertLessThanOrEqual(workoutDrop, 32)

        // Fim do dia baixo na faixa 5...25
        XCTAssertGreaterThanOrEqual(battery.left, 5)
        XCTAssertLessThanOrEqual(battery.left, 25)
    }

    // MARK: - Cenário 3: Estresse parado (rhrBase + 22 e +30, passos < 50) > dia calmo

    func testScenario3SedentaryStressAlwaysDrainsStrictlyMoreThanCalmDayIncludingPlus22Band() {
        let history = makeHistory(days: 60, sdnnMs: 60.0, rhrNight: 55.0, rhrSpread: 0.0)
        let neutralNight = NightRecoveryMetrics(
            nightLnSDNN: log(60.0),
            nightSDNNMedianMs: 60.0,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: 55.0,
            hoursSlept: 8.0,
            sleepEfficiency: 0.92
        )

        // Dia calmo: acordado com FC basal (68 bpm) e passos 40
        let calmBlocks = makeDayBlocks(sleepBlockCount: 96) { _, _, _ in
            (hr: 68.0, steps: 40, isWorkout: false)
        }
        // Dia com estresse leve parado: FC = rhrBase + 22 = 77 bpm, passos = 10 (valida correção do bug +20...+24)
        let mildStressBlocks = makeDayBlocks(sleepBlockCount: 96) { _, _, _ in
            (hr: 77.0, steps: 10, isWorkout: false)
        }
        // Dia com estresse alto parado: FC = rhrBase + 30 = 85 bpm, passos = 10
        let highStressBlocks = makeDayBlocks(sleepBlockCount: 96) { _, _, _ in
            (hr: 85.0, steps: 10, isWorkout: false)
        }

        let calmBattery = computeBattery(raw: makeRawDay(night: neutralNight, blocks: calmBlocks), history: history, previousDayEndingLevel: 40)
        let mildStressBattery = computeBattery(raw: makeRawDay(night: neutralNight, blocks: mildStressBlocks), history: history, previousDayEndingLevel: 40)
        let highStressBattery = computeBattery(raw: makeRawDay(night: neutralNight, blocks: highStressBlocks), history: history, previousDayEndingLevel: 40)

        XCTAssertGreaterThan(
            mildStressBattery.drained,
            calmBattery.drained,
            "Estresse parado a rhrBase + 22 bpm DEVE drenar estritamente mais que o basal (-0.20)"
        )
        XCTAssertGreaterThan(
            highStressBattery.drained,
            mildStressBattery.drained,
            "Estresse parado a rhrBase + 30 bpm deve drenar ainda mais que +22 bpm"
        )
        XCTAssertLessThan(mildStressBattery.left, calmBattery.left)
        XCTAssertLessThan(highStressBattery.left, mildStressBattery.left)
        XCTAssertEqual(mildStressBattery.stressMinutes, 192 * 5)
    }

    // MARK: - Cenário 4: Atividade leve / sem FC (steps > 300) drena pelo menos basal (-0.20)

    func testScenario4LightActivityAndMissingHRWithHighStepsNeverDrainLessThanBasal() {
        let history = makeHistory(days: 60, sdnnMs: 60.0, rhrNight: 55.0, rhrSpread: 0.0)
        let night = NightRecoveryMetrics(
            nightLnSDNN: log(60.0),
            nightSDNNMedianMs: 60.0,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: 55.0,
            hoursSlept: 8.0,
            sleepEfficiency: 0.92
        )

        // Bloco 96: atividade leve COM FC muito baixa (68 bpm -> TRIMP minúsculo) + 350 passos
        // Bloco 97: atividade SEM leitura de FC (hr == nil) + 500 passos
        let blocks = makeDayBlocks(sleepBlockCount: 96) { idx, _, _ in
            if idx == 96 {
                return (hr: 68.0, steps: 350, isWorkout: false)
            }
            if idx == 97 {
                return (hr: nil, steps: 500, isWorkout: false)
            }
            return (hr: 68.0, steps: 40, isWorkout: false)
        }
        let raw = makeRawDay(night: night, blocks: blocks)
        let battery = computeBattery(raw: raw, history: history, previousDayEndingLevel: 50)

        let lightWithHR = battery.timeline.first(where: { $0.id == 96 })!
        let missingHRWithSteps = battery.timeline.first(where: { $0.id == 97 })!
        let basalPerBlock = -(BodyBatteryEngine.kBasal * BodyBatteryEngine.dtHours)

        XCTAssertLessThan(lightWithHR.delta, basalPerBlock, "Atividade leve jamais pode drenar menos que o basal")
        XCTAssertLessThan(missingHRWithSteps.delta, basalPerBlock, "Atividade sem FC com 500 passos deve drenar estritamente mais que o basal")
    }

    // MARK: - Cenário 5: allowAwakeMicroRecharge == false (monotônico) vs true (apenas após 4 blocos)

    func testScenario5AwakeMicroRechargeOffIsMonotonicAndOnRequiresFourConsecutiveDeepRestBlocks() {
        let history = makeHistory(days: 60, sdnnMs: 60.0, rhrNight: 55.0, rhrSpread: 0.0)
        let night = NightRecoveryMetrics(
            nightLnSDNN: log(60.0),
            nightSDNNMedianMs: 60.0,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: 55.0,
            hoursSlept: 6.0, // 72 blocos -> acorda abaixo de 100 para não saturar no teto
            sleepEfficiency: 0.90
        )

        // 0..<72 sono; 72..<90 basal (18 blocos para descer um pouco); 90..<100 10 blocos seguidos de repouso profundo (FC 58 <= 55+8, passos 5 < 20)
        let blocks = makeDayBlocks(sleepBlockCount: 72) { idx, _, _ in
            if idx >= 90 && idx < 100 {
                return (hr: 58.0, steps: 5, isWorkout: false)
            }
            return (hr: 70.0, steps: 45, isWorkout: false)
        }
        let raw = makeRawDay(night: night, blocks: blocks)

        // Modo padrão (desligado): NENHUM bloco acordado aumenta a bateria
        let offBattery = computeBattery(raw: raw, history: history, previousDayEndingLevel: 25, allowAwakeMicroRecharge: false)
        let offAwake = offBattery.timeline.filter { $0.id >= 72 }
        for i in 1..<offAwake.count {
            XCTAssertLessThanOrEqual(
                offAwake[i].level,
                offAwake[i - 1].level,
                "Com allowAwakeMicroRecharge == false, bateria acordada nunca pode aumentar (bloco \(offAwake[i].id))"
            )
            XCTAssertLessThanOrEqual(offAwake[i].delta, 0.0)
        }
        // Nos 3 primeiros blocos de repouso (90, 91, 92) drena vigília normal; no 4º bloco (93) desacelera fortemente para 0.35 * k_basal
        XCTAssertLessThan(offBattery.timeline[90].delta, -0.10)
        XCTAssertLessThan(offBattery.timeline[92].delta, -0.10)
        XCTAssertGreaterThan(offBattery.timeline[93].delta, offBattery.timeline[92].delta, "4º bloco consecutivo de repouso deve desacelerar a drenagem")
        XCTAssertLessThanOrEqual(offBattery.timeline[93].delta, 0.0)

        // Modo ligado: 3 primeiros blocos ainda drenam < 0; a partir do 4º bloco (20 min) aplica micro-recarga > 0
        let onBattery = computeBattery(raw: raw, history: history, previousDayEndingLevel: 25, allowAwakeMicroRecharge: true)
        XCTAssertLessThan(onBattery.timeline[90].delta, 0.0)
        XCTAssertLessThan(onBattery.timeline[91].delta, 0.0)
        XCTAssertLessThan(onBattery.timeline[92].delta, 0.0)
        XCTAssertGreaterThan(onBattery.timeline[93].delta, 0.0)
        XCTAssertGreaterThan(onBattery.timeline[99].delta, 0.0)
        XCTAssertGreaterThan(onBattery.left, offBattery.left)
    }

    // MARK: - Cenário 5b: Repouso acordado freia a queda (dia com repouso vs. dia idêntico sem repouso)

    func testScenario5bAwakeRestEndsMeaningfullyHigherThanIdenticalDayWithoutRest() throws {
        let history = makeHistory(days: 60, sdnnMs: 60.0, rhrNight: 55.0, rhrSpread: 0.0)
        // Noite boa de 8h (blocos 0..<96) partindo de 95: os dois dias acordam saturados em 100
        let night = NightRecoveryMetrics(
            nightLnSDNN: log(70.0),
            nightSDNNMedianMs: 70.0,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: 52.0,
            hoursSlept: 8.0,
            sleepEfficiency: 0.95
        )
        // rhrBase = 55: FC 58 e 5 passos = repouso profundo (<= 63 bpm, < 20 passos);
        // FC 70 e 45 passos = custo basal (-0,20/bloco), sem estresse (<= 75) nem atividade (<= 300 passos)
        let rest: (hr: Double?, steps: Int, isWorkout: Bool) = (hr: 58.0, steps: 5, isWorkout: false)
        let basal: (hr: Double?, steps: Int, isWorkout: Bool) = (hr: 70.0, steps: 45, isWorkout: false)

        func battery(_ awake: (Int) -> (hr: Double?, steps: Int, isWorkout: Bool)) -> BodyBatteryResult {
            let blocks = makeDayBlocks(sleepBlockCount: 96) { idx, _, _ in awake(idx) }
            return computeBattery(raw: makeRawDay(night: night, blocks: blocks), history: history, previousDayEndingLevel: 95)
        }

        let noRest = battery { _ in basal }

        // 1) 16h acordado (192 blocos) inteiro em repouso profundo vs. inteiro em vigília normal.
        //    No Stock-and-Flow v3: repouso sustentado (>= 20 min) desacelera para -0.35 * k_basal * dt (~-0.0467/bloco),
        //    fechando perto de ~91 pts, enquanto a vigília normal (basal circadiano + stress leve) fecha ~67 pts.
        let allDayRest = battery { _ in rest }

        XCTAssertEqual(noRest.timeline[95].level, 100)
        XCTAssertEqual(allDayRest.timeline[95].level, 100)
        XCTAssertLessThanOrEqual(noRest.left, 72, "Dia sem repouso deve fechar bem abaixo do dia em repouso (obtido: \(noRest.left))")
        XCTAssertGreaterThanOrEqual(allDayRest.left, 85, "Dia todo em repouso deve fechar >= 85 (obtido: \(allDayRest.left))")
        XCTAssertGreaterThanOrEqual(
            allDayRest.left - noRest.left,
            20,
            "O repouso deve render >= 20 pts a mais que o dia idêntico sem repouso (obtido: \(allDayRest.left - noRest.left))"
        )
        // Os 15 min iniciais (3 blocos) ainda drenam em vigília normal; no 4º bloco (20 min) entra na desaceleração de repouso (-0.35 * k_basal * dt)
        let expectedDeepRestDelta = -(0.35 * BodyBatteryEngine.kBasal * BodyBatteryEngine.dtHours)
        XCTAssertLessThan(allDayRest.timeline[98].delta, expectedDeepRestDelta, "Antes de 20 min consecutivos o repouso ainda drena no basal normal")
        XCTAssertEqual(allDayRest.timeline[99].delta, expectedDeepRestDelta, accuracy: 0.001)

        // 2) Dia comum com três pausas de 1h (12 blocos cada) vs. o mesmo dia sem pausas.
        //    Cada pausa poupa ~1.2–1.3 pts -> ganho total ~3–5 pts.
        let restWindows = [120..<132, 168..<180, 216..<228]
        let withBreaks = battery { idx in restWindows.contains { $0.contains(idx) } ? rest : basal }

        XCTAssertGreaterThanOrEqual(
            withBreaks.left - noRest.left,
            2,
            "Três pausas de 1h devem preservar bateria mensurável (obtido: \(withBreaks.left - noRest.left))"
        )
        XCTAssertLessThanOrEqual(withBreaks.left - noRest.left, 7)
    }

    // MARK: - Cenário 6: Limites absolutos 5...100, saturação no teto 100 e left == timeline.last?.level

    func testScenario6StrictBounds5To100CeilingSaturationAndSingleSourceOfTruth() throws {
        let history = makeHistory(days: 60, sdnnMs: 60.0, rhrNight: 55.0)

        // Saturação no teto 100 na madrugada partindo de 96, seguida de treino pesado à tarde
        let richNight = NightRecoveryMetrics(
            nightLnSDNN: log(85.0),
            nightSDNNMedianMs: 85.0,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: 50.0,
            hoursSlept: 8.0,
            sleepEfficiency: 0.96
        )
        let blocks = makeDayBlocks(sleepBlockCount: 96) { idx, _, _ in
            if idx >= 180 && idx < 192 {
                return (hr: 165.0, steps: 700, isWorkout: true)
            }
            return (hr: 70.0, steps: 40, isWorkout: false)
        }
        let batteryTop = computeBattery(raw: makeRawDay(night: richNight, blocks: blocks), history: history, previousDayEndingLevel: 96)

        XCTAssertTrue(batteryTop.timeline.allSatisfy { $0.level >= 5 && $0.level <= 100 })
        XCTAssertEqual(batteryTop.timeline[95].level, 100, "Sono deve saturar exatamente em 100")
        XCTAssertEqual(batteryTop.charged, 4, "Apenas a carga efetivamente aplicada (96 -> 100) deve ser somada")
        XCTAssertEqual(batteryTop.left, batteryTop.timeline.last?.level)
        XCTAssertLessThan(batteryTop.left, 75, "Não pode haver salto artificial para 100 no fim do dia")

        // Saturação no piso estrito 5 durante dia extremo sem sono
        let noSleep = NightRecoveryMetrics(
            nightLnSDNN: nil,
            nightSDNNMedianMs: nil,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: 62.0,
            hoursSlept: 0.0,
            sleepEfficiency: 0.0
        )
        let brutalBlocks = makeDayBlocks(sleepBlockCount: 0) { _, _, _ in
            (hr: 165.0, steps: 700, isWorkout: true)
        }
        let batteryFloor = computeBattery(raw: makeRawDay(night: noSleep, blocks: brutalBlocks), history: history, previousDayEndingLevel: 12)

        XCTAssertEqual(batteryFloor.left, 5, "Piso absoluto deve ser estritamente 5 (nunca 0)")
        XCTAssertTrue(batteryFloor.timeline.allSatisfy { $0.level >= 5 && $0.level <= 100 })
        XCTAssertEqual(batteryFloor.left, batteryFloor.timeline.last?.level)
    }

    // MARK: - Cenário 7: Calibração (< 7 noites) e falta de HRV noturna -> zHRV = 0 sem crash/NaN

    func testScenario7CalibrationUnder7NightsAndMissingNightHRVProducesZeroZHRVWithoutNaN() {
        let shortHistory = makeHistory(days: 6, sdnnMs: 60.0, rhrNight: 55.0)
        let nightWithHRV = NightRecoveryMetrics(
            nightLnSDNN: log(85.0),
            nightSDNNMedianMs: 85.0,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: 50.0,
            hoursSlept: 7.5,
            sleepEfficiency: 0.90
        )
        let blocks = makeDayBlocks(sleepBlockCount: 90) { _, _, _ in
            (hr: 68.0, steps: 30, isWorkout: false)
        }

        let calibratingBattery = computeBattery(
            raw: makeRawDay(night: nightWithHRV, blocks: blocks),
            history: shortHistory,
            previousDayEndingLevel: 40
        )
        XCTAssertTrue(calibratingBattery.isCalibrating)
        XCTAssertEqual(calibratingBattery.calibrationValidNights, 6)
        XCTAssertEqual(calibratingBattery.calibrationTargetNights, 7)
        XCTAssertTrue(calibratingBattery.zHRV?.isFinite ?? false)
        XCTAssertTrue(calibratingBattery.zRHR?.isFinite ?? false)
        XCTAssertTrue(calibratingBattery.recoveryFactorQ?.isFinite ?? false)
        XCTAssertGreaterThanOrEqual(calibratingBattery.left, 5)
        XCTAssertLessThanOrEqual(calibratingBattery.left, 100)

        // Histórico calibrado (30 dias), mas noite SEM leitura de HRV (nil)
        let fullHistory = makeHistory(days: 30, sdnnMs: 60.0, rhrNight: 55.0)
        let nightMissingHRV = NightRecoveryMetrics(
            nightLnSDNN: nil,
            nightSDNNMedianMs: nil,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: 55.0,
            hoursSlept: 7.5,
            sleepEfficiency: 0.85
        )
        let missingHRVBattery = computeBattery(
            raw: makeRawDay(night: nightMissingHRV, blocks: blocks),
            history: fullHistory,
            previousDayEndingLevel: 40
        )
        XCTAssertEqual(missingHRVBattery.zHRV ?? -99, 0.0, accuracy: 0.0001)
        XCTAssertNil(missingHRVBattery.hrvSourceUsed)
        XCTAssertTrue(missingHRVBattery.recoveryFactorQ?.isFinite ?? false)
        XCTAssertTrue(missingHRVBattery.timeline.allSatisfy { $0.delta.isFinite && $0.level >= 5 && $0.level <= 100 })
    }

    // MARK: - Cenário 8: Fase 3 (RMSSDEngine + isolamento estrito de baselines RMSSD vs SDNN)

    func testScenario8RMSSDEngineFilteringMathAndStrictBaselineIsolation() throws {
        // 8A. Matemática exata de RMSSD:
        // Sequência de 22 batimentos gerando 21 intervalos RR alternando 800 ms e 840 ms -> 20 diferenças sucessivas de ±40 ms.
        // RMSSD exato = sqrt(mean((±40)^2)) = 40.0 ms!
        var t: TimeInterval = 0.0
        var exactBeats: [(timeSinceStart: TimeInterval, precededByGap: Bool)] = [(0.0, false)]
        for i in 0..<21 {
            let rrSec = (i % 2 == 0) ? 0.800 : 0.840
            t += rrSec
            exactBeats.append((t, false))
        }
        let exactRMSSD = try XCTUnwrap(RMSSDEngine.computeRMSSD(beats: exactBeats))
        XCTAssertEqual(exactRMSSD, 40.0, accuracy: 0.0001)

        // 8B. Exigência mínima de >= 20 diferenças sucessivas: 19 diferenças deve retornar nil
        let only19Diffs = Array(exactBeats.prefix(21)) // 21 batimentos = 20 RRs = 19 diferenças
        XCTAssertNil(RMSSDEngine.computeRMSSD(beats: only19Diffs))

        // 8C. Quebra de sequência em precededByGap == true, descarte de RR fora de 300...2000ms e variação > 20%:
        // Inserimos um gap + um RR impossível de 150ms + um RR impossível de 2500ms + um salto ectópico >20%
        // no meio de duas séries limpas com variação exata de ±30 ms (12 diffs + 12 diffs = 24 diffs válidas -> RMSSD = 30.0 ms!).
        var mixedBeats: [(timeSinceStart: TimeInterval, precededByGap: Bool)] = []
        var cur: TimeInterval = 0.0
        mixedBeats.append((cur, false))
        for i in 0..<13 { // 13 RRs -> 12 diffs de ±30 ms
            cur += (i % 2 == 0) ? 0.800 : 0.830
            mixedBeats.append((cur, false))
        }
        // Gap explícito atravessando 5.0 segundos (jamais pode entrar como RR)
        cur += 5.0
        mixedBeats.append((cur, true))
        // Batimento com RR < 300ms (150ms -> descartado e quebra sequência)
        cur += 0.150
        mixedBeats.append((cur, false))
        // Batimento com RR > 2000ms (2400ms -> descartado e quebra sequência)
        cur += 2.400
        mixedBeats.append((cur, false))
        // Salto ectópico > 20% dentro da faixa 300...2000ms: 800ms -> 1150ms (+43.75% > 20% -> descartado) -> 800ms (-30.4% > 20% -> descartado)
        cur += 0.800
        mixedBeats.append((cur, false))
        cur += 1.150
        mixedBeats.append((cur, false))
        // Segunda série limpa iniciando em 800ms e alternando 800/830ms (13 RRs -> 12 diffs válidas de ±30ms)
        for i in 0..<13 {
            cur += (i % 2 == 0) ? 0.800 : 0.830
            mixedBeats.append((cur, false))
        }

        let filteredRMSSD = try XCTUnwrap(RMSSDEngine.computeRMSSD(beats: mixedBeats))
        XCTAssertEqual(filteredRMSSD, 30.0, accuracy: 3.0, "Gaps, RRs fora de 300...2000ms e artefatos devem ser filtrados/corrigidos por Lipponen-Tarvainen preservando RMSSD próximo de 30 ms")

        // 8D. Isolamento estrito de baselines (RMSSD NUNCA compara contra SDNN nem vice-versa):
        // Histórico com 35 dias APENAS de SDNN (~40 ms) e 0 dias de RMSSD:
        // Noite atual tem RMSSD = 95 ms e SDNN = 40 ms.
        // Como rmssdValidDays == 0 (< 7) e SDNN está calibrado, o motor DEVE usar SDNN (zHRV ≈ 0) e JAMAIS comparar RMSSD 95 contra SDNN 40!
        let sdnnOnlyHistory = makeHistory(days: 35, sdnnMs: 40.0, sdnnSpread: 2.0, rmssdMs: nil, rhrNight: 55.0)
        let nightBoth = NightRecoveryMetrics(
            nightLnSDNN: log(40.0),
            nightSDNNMedianMs: 40.0,
            nightLnRMSSD: log(95.0),
            nightRMSSDMs: 95.0,
            nightLowest30mHRBpm: 55.0,
            hoursSlept: 8.0,
            sleepEfficiency: 0.92
        )
        let blocks = makeDayBlocks(sleepBlockCount: 96) { _, _, _ in (hr: 68.0, steps: 30, isWorkout: false) }
        let isolatedSDNNResult = computeBattery(
            raw: makeRawDay(night: nightBoth, blocks: blocks),
            history: sdnnOnlyHistory,
            previousDayEndingLevel: 40
        )
        XCTAssertEqual(isolatedSDNNResult.hrvSourceUsed, "VFC (SDNN)")
        XCTAssertEqual(isolatedSDNNResult.zHRV ?? -99, 0.0, accuracy: 0.15, "RMSSD de 95 ms não pode contaminar baseline de SDNN de 40 ms")

        // Agora histórico com 35 dias de SDNN (~30 ms) E 35 dias separados de RMSSD (~90 ms):
        // Noite atual tem RMSSD = 90 ms (exatamente na média de RMSSD) e SDNN = 30 ms.
        // Motor DEVE escolher RMSSD ("VFC (RMSSD)") e calcular zHRV ≈ 0 (jamais +2.0 comparando 90 contra SDNN 30!).
        let bothHistory = makeHistory(days: 35, sdnnMs: 30.0, sdnnSpread: 2.0, rmssdMs: 90.0, rmssdSpread: 3.0, rhrNight: 55.0)
        let nightMatchesRMSSD = NightRecoveryMetrics(
            nightLnSDNN: log(30.0),
            nightSDNNMedianMs: 30.0,
            nightLnRMSSD: log(90.0),
            nightRMSSDMs: 90.0,
            nightLowest30mHRBpm: 55.0,
            hoursSlept: 8.0,
            sleepEfficiency: 0.92
        )
        let isolatedRMSSDResult = computeBattery(
            raw: makeRawDay(night: nightMatchesRMSSD, blocks: blocks),
            history: bothHistory,
            previousDayEndingLevel: 40
        )
        XCTAssertEqual(isolatedRMSSDResult.hrvSourceUsed, "VFC (RMSSD)")
        XCTAssertEqual(isolatedRMSSDResult.zHRV ?? -99, 0.0, accuracy: 0.15, "Baseline isolado de RMSSD deve avaliar 90 ms contra média RMSSD 90 ms (z ≈ 0)")
    }

    // MARK: - Retrocompatibilidade JSON, Eficiência sem inBed, Perfil Biométrico e Contexto IA

    func testBackwardCompatibleJournalDecodingAndFeelingScores() throws {
        // JSON antigo (sem morningFeelingScore nem eveningFeelingScore) deve importar sem erro
        let legacyJSON = """
        {
          "appName": "VitalPulse",
          "entries": {
            "2026-06-15": {
              "dayKey": "2026-06-15",
              "note": "Backup legado",
              "selectedTagIDs": ["hydration_ok"],
              "updatedAt": "2026-06-15T12:00:00Z"
            }
          },
          "exportedAt": "2026-06-15T12:00:00Z",
          "goals": {
            "activeEnergyTargetKcal": 500,
            "sleepTargetMinutes": 480,
            "stepsTarget": 8000
          },
          "schemaVersion": 1
        }
        """
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseLegacyJournal-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = JournalStore(baseURL: tempDir)
        let report = try store.importJSONData(Data(legacyJSON.utf8), strategy: .replace)
        XCTAssertEqual(report.importedEntriesCount, 1)
        let legacyEntry = store.entry(for: "2026-06-15")
        XCTAssertEqual(legacyEntry.note, "Backup legado")
        XCTAssertNil(legacyEntry.morningFeelingScore)
        XCTAssertNil(legacyEntry.eveningFeelingScore)

        // Atualizar notas subjetivas (1–5) e validar roundtrip
        store.updateMorningFeeling(4, for: "2026-06-15")
        store.updateEveningFeeling(5, for: "2026-06-15")
        let exported = try store.exportJSONData()
        let store2 = JournalStore(baseURL: tempDir.appendingPathComponent("reimport", isDirectory: true))
        _ = try store2.importJSONData(exported, strategy: .replace)
        XCTAssertEqual(store2.entry(for: "2026-06-15").morningFeelingScore, 4)
        XCTAssertEqual(store2.entry(for: "2026-06-15").eveningFeelingScore, 5)
    }

    func testSleepEfficiencyIgnoresInBedAndFallbacksTo085() {
        // 450 min asleep + 50 min awake -> 0.90 exato (ignora inBed)
        XCTAssertEqual(NightRecoveryMetrics.computeSleepEfficiency(asleepMinutes: 450, awakeMinutes: 50), 0.90, accuracy: 0.0001)
        // Sem registro de awake -> fallback seguro 0.85
        XCTAssertEqual(NightRecoveryMetrics.computeSleepEfficiency(asleepMinutes: 450, awakeMinutes: 0), 0.85, accuracy: 0.0001)
        // Sem sono -> 0.0
        XCTAssertEqual(NightRecoveryMetrics.computeSleepEfficiency(asleepMinutes: 0, awakeMinutes: 0), 0.0, accuracy: 0.0001)
    }

    func testBiometricProfileMaxHRPriorityAndCacheSchemaVersionBumped() {
        // O valor que o usuário editou sempre vence o pico dos treinos.
        XCTAssertEqual(BiometricProfile.resolveMaxHeartRate(observedWorkoutMaxHR30d: 186, userEditedMaxHeartRateBpm: 178, ageYears: 40), 178)
        // Pico acima da estimativa (185) sobe a máxima; pico abaixo não baixa.
        XCTAssertEqual(BiometricProfile.resolveMaxHeartRate(observedWorkoutMaxHR30d: 192, userEditedMaxHeartRateBpm: nil, ageYears: 40), 192)
        XCTAssertEqual(BiometricProfile.resolveMaxHeartRate(observedWorkoutMaxHR30d: 165, userEditedMaxHeartRateBpm: nil, ageYears: 40), 185)
        // Pico absurdo (> estimativa + 25) é erro do sensor e é ignorado.
        XCTAssertEqual(BiometricProfile.resolveMaxHeartRate(observedWorkoutMaxHR30d: 228, userEditedMaxHeartRateBpm: nil, ageYears: 40), 185)
        // 16 anos: 211 - 0,64 × 16 = 200,8 -> 201; treino de 172 não derruba a máxima.
        let teen = BiometricProfile(biologicalSex: .male, ageYears: 16, observedWorkoutMaxHR30dBpm: 172)
        XCTAssertEqual(teen.effectiveMaxHeartRate(), 201)
        XCTAssertEqual(teen.effectiveMaxHeartRate(userGoalsMaxHeartRateBpm: 205), 205)
        XCTAssertEqual(BiometricProfile.resolveMaxHeartRate(observedWorkoutMaxHR30d: nil, userEditedMaxHeartRateBpm: 178, ageYears: 40), 178)
        // Nes/HUNT: 211 - 0.64 * 40 = 185.4 -> 185 bpm (nunca 220 - idade)
        XCTAssertEqual(BiometricProfile.resolveMaxHeartRate(observedWorkoutMaxHR30d: nil, userEditedMaxHeartRateBpm: nil, ageYears: 40), 185)
        XCTAssertEqual(BiometricProfile.resolveMaxHeartRate(observedWorkoutMaxHR30d: nil, userEditedMaxHeartRateBpm: nil, ageYears: nil), 190)
        XCTAssertGreaterThanOrEqual(DailySummaryCache.currentSchemaVersion, 3)
    }

    func testHealthContextBuilderIncludesBatteryV2FactorsAndExplanationOnlyRule() {
        let history = makeHistory(days: 20, sdnnMs: 60.0, rmssdMs: 70.0, rhrNight: 55.0)
        let night = NightRecoveryMetrics(
            nightLnSDNN: log(62.0),
            nightSDNNMedianMs: 62.0,
            nightLnRMSSD: log(75.0),
            nightRMSSDMs: 75.0,
            nightLowest30mHRBpm: 53.0,
            hoursSlept: 8.0,
            sleepEfficiency: 0.94
        )
        let blocks = makeDayBlocks(sleepBlockCount: 96) { idx, _, _ in
            if idx >= 108 && idx < 120 { return (hr: 150.0, steps: 600, isWorkout: true) }
            return (hr: 68.0, steps: 40, isWorkout: false)
        }
        let raw = makeRawDay(night: night, blocks: blocks)
        let summary = BiometricPipeline.compute(
            rawMetrics: raw,
            history: history,
            previousDayEndingBattery: 45,
            isMock: false,
            now: fixedDay.addingTimeInterval(24 * 3600),
            calendar: calendar
        )
        let context = HealthContextBuilder.build(
            summary: summary,
            last7Days: Array(history.suffix(7)),
            goals: .default,
            journalEntry: DailyJournalEntry(dayKey: summary.dayKey, morningFeelingScore: 4, eveningFeelingScore: 3),
            referenceDate: fixedDay,
            calendar: calendar
        )

        XCTAssertTrue(context.contains("VFC (RMSSD)"))
        XCTAssertTrue(context.contains("zHRV"))
        XCTAssertTrue(context.contains("zRHR"))
        XCTAssertTrue(context.contains("TRIMP do dia"))
        XCTAssertTrue(context.contains("sensação manhã 4/5"))
        XCTAssertTrue(HealthContextBuilder.systemInstructions.contains("APENAS EXPLIQUE"))
    }
}
