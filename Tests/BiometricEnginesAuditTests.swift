import Foundation
import XCTest
@testable import VitalPulse

/// Auditoria científica dos motores com cenários sintéticos determinísticos (sem dados pessoais),
/// na cadência real do Apple Watch: FC de fundo a cada ~3–10 min, 4–15 VFC (SDNN) por dia e pausa
/// de 45–90 min para carregar.
final class BiometricEnginesAuditTests: XCTestCase {
    private var calendar: Calendar!
    /// 15/06/2026 00:00 UTC.
    private var day: Date!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar = cal
        day = cal.date(from: DateComponents(year: 2026, month: 6, day: 15))!
    }

    // MARK: - Fixture

    private func at(_ hours: Double) -> Date { day.addingTimeInterval(hours * 3600.0) }

    /// FC a cada `every` min em [from, to) horas do dia (negativo = véspera), exceto nas `pauses`.
    private func heartRate(
        from: Double, to: Double, every minutes: Double,
        pauses: [ClosedRange<Double>] = [],
        bpm: (Double) -> Double
    ) -> [TimedMetricSample] {
        stride(from: from * 60.0, to: to * 60.0, by: minutes).compactMap { minute in
            let h = minute / 60.0
            guard !pauses.contains(where: { $0.contains(h) }) else { return nil }
            return TimedMetricSample(value: bpm(h), date: at(h), sourceName: "Apple Watch")
        }
    }

    private func sdnn(_ hours: [Double], ms: Double = 48.0) -> [TimedMetricSample] {
        hours.map { TimedMetricSample(value: ms, date: at($0), sourceName: "Apple Watch") }
    }

    private func sleepSummary(_ window: ClosedRange<Double>?) -> RawSleepSummary {
        guard let window else { return .empty }
        let asleep = Int(((window.upperBound - window.lowerBound) * 60.0).rounded())
        let rem = asleep * 22 / 100
        let core = asleep * 58 / 100
        return RawSleepSummary(
            totalAsleepMinutes: asleep,
            remMinutes: rem,
            coreMinutes: core,
            deepMinutes: asleep - rem - core,
            unspecifiedMinutes: 0,
            awakeMinutes: 15,
            inBedMinutes: asleep + 15,
            bedtimeStart: at(window.lowerBound),
            wakeTimeEnd: at(window.upperBound),
            selectedSourceDescription: "Apple Watch",
            rawSampleCount: 30
        )
    }

    private func workout(_ window: ClosedRange<Double>, code: UInt = 37, avgHR: Double, kcal: Double) -> RawWorkoutSummary {
        RawWorkoutSummary(
            id: UUID(), activityTypeCode: code, activityName: "Treino",
            startDate: at(window.lowerBound), endDate: at(window.upperBound),
            durationSeconds: (window.upperBound - window.lowerBound) * 3600.0,
            activeEnergyKcal: kcal, distanceMeters: nil,
            avgHeartRateBpm: avgHR, maxHeartRateBpm: avgHR + 8,
            hasGPSRoute: false, routePointCount: 0, routePoints: [], sourceName: "Apple Watch"
        )
    }

    /// Dia como o `HealthKitDataSource` monta: blocos de 5 min só até `now`, FC média por bloco.
    private func rawDay(
        now: Date,
        hr: [TimedMetricSample],
        hrv: [TimedMetricSample] = [],
        sleep: ClosedRange<Double>?,
        naps: [ClosedRange<Double>] = [],
        workouts: [RawWorkoutSummary] = [],
        steps: (Double) -> Int = { _ in 30 },
        activeKcal: Double = 380,
        restingHR: Double? = 56,
        spo2: Double? = nil,
        totalSteps: Int? = nil,
        sleepOverride: RawSleepSummary? = nil
    ) -> RawDayMetrics {
        let blockCount = max(0, min(288, Int(now.timeIntervalSince(day) / 300.0)))
        let blocks: [FiveMinuteActivityBlock] = (0..<blockCount).map { idx in
            let start = day.addingTimeInterval(Double(idx) * 300.0)
            let end = start.addingTimeInterval(300.0)
            let h = Double(idx) / 12.0
            // Como o HealthKitDataSource: a média do bloco só usa FC já saneada (25–240 bpm).
            let values = hr.filter { $0.isPlausibleHeartRate && $0.date >= start && $0.date < end }.map(\.value)
            let isNap = naps.contains { $0.contains(h) }
            let isSleep = isNap || (sleep?.contains(h) ?? false)
            return FiveMinuteActivityBlock(
                index: idx, startDate: start, endDate: end,
                avgHeartRateBpm: values.isEmpty ? nil : values.reduce(0, +) / Double(values.count),
                steps: isSleep ? 0 : steps(h),
                isSleep: isSleep,
                isWorkout: workouts.contains { $0.startDate < end && $0.endDate > start },
                sleepStage: isNap ? .nap : nil,
                isNapCharging: isNap
            )
        }
        return RawDayMetrics(
            date: day,
            steps: totalSteps ?? blocks.reduce(0) { $0 + $1.steps },
            activeEnergyKcal: activeKcal,
            basalEnergyKcal: 1650,
            restingHeartRateBpm: restingHR,
            heartRateSummary: .empty,
            heartRateSamples: hr,
            sleepHeartRateAvgBpm: sleep == nil ? nil : 52,
            hrvSamples: hrv,
            sleepSummary: sleepOverride ?? sleepSummary(sleep),
            respiratoryRateSummary: .empty,
            wristTemperatureCelsius: nil,
            wristTemperatureDate: nil,
            heartRateRecoveryBpm: nil,
            heartRateRecoveryDate: nil,
            workouts: workouts,
            recentWorkouts: [],
            metricErrors: [:],
            fetchedAt: now,
            fiveMinuteBlocks: blocks,
            biometricProfile: BiometricProfile(biologicalSex: .male, ageYears: 32, maxHeartRateBpm: 190),
            naps: naps.map {
                NapSession(
                    startDate: at($0.lowerBound), endDate: at($0.upperBound),
                    durationMinutes: Int((($0.upperBound - $0.lowerBound) * 60.0).rounded()), averageHR: 58
                )
            },
            oxygenSaturationPercent: spo2
        )
    }

    /// Histórico estável de `days` noites (SDNN ~48 ms, FC noturna ~52 bpm), excluindo o dia avaliado.
    /// `sleepScore` e `lnRMSSD` recebem o número de dias atrás (1 = ontem) e devolvem o valor daquela noite.
    private func history(
        days: Int,
        sleepScore: (Int) -> Int? = { _ in nil },
        lnRMSSD: (Int) -> Double? = { _ in nil },
        vo2: (Int) -> Double? = { _ in nil }
    ) -> [DailyBaselineSample] {
        (1...max(1, days)).prefix(days).map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: day)!
            let wave = Double(offset % 3 - 1)
            return DailyBaselineSample(
                dayKey: DayKey.string(for: date, calendar: calendar),
                date: date,
                totalSleepMinutes: 450 + Int(wave) * 20,
                remMinutes: 95, deepMinutes: 70,
                restingHeartRateBpm: 56 + wave,
                sleepHeartRateAvgBpm: 52 + wave,
                hrvSdnAvgMs: 48 + wave * 4,
                respiratoryRateAvg: 14.2 + wave * 0.3,
                wristTemperatureCelsius: 36.3 + wave * 0.1,
                activeEnergyKcal: 420,
                dailyTrainingLoad: 35,
                bodyBatteryLeft: 40,
                nightLnSDNN: log(48 + wave * 4),
                nightLnRMSSD: lnRMSSD(offset),
                nightLowest30mHRBpm: 50 + wave,
                sleepEfficiency: 0.93,
                batteryEndOfDay: 40,
                bedtimeOffsetMinutes: -45 + wave * 10,
                wakeHourLocal: 6.75,
                oxygenSaturationPercent: 97.5 + wave * 0.2,
                vo2MaxMlKgMin: vo2(offset),
                sleepScore: sleepScore(offset)
            )
        }
    }

    private func pipeline(
        _ raw: RawDayMetrics, history: [DailyBaselineSample], carry: Int?, now: Date
    ) -> ComputedDaySummary {
        BiometricPipeline.compute(
            rawMetrics: raw,
            history: history,
            previousDayEndingBattery: carry,
            isMock: false,
            targetSleepMinutes: 480,
            cachedHistoryDaysCount: history.count,
            fetchedHistoryDaysCount: 0,
            now: now,
            calendar: calendar
        )
    }

    private func level(_ battery: BodyBatteryResult, atHour hour: Double) -> Int? {
        battery.timeline.last(where: { $0.timestamp <= at(hour) })?.level
    }

    // MARK: - 1. Confiança da Bateria (cenários A, B, C)

    /// A: 10:00, sono 7h30m, FC a cada 6 min desde 00:00 com 45 min de carregamento, 4 SDNN → Alta.
    func testConfidenceScenarioARealWatchDayIsHigh() {
        let now = at(10)
        let hr = heartRate(from: -0.75, to: 10, every: 6, pauses: [7.25...7.99]) { $0 < 6.75 ? 52 : 74 }
        let raw = rawDay(now: now, hr: hr, hrv: sdnn([-0.2, 2.5, 4.8, 8.6]), sleep: -0.75...6.75)
        let battery = pipeline(raw, history: history(days: 30), carry: 38, now: now).bodyBattery

        XCTAssertEqual(battery.confidenceLevel, .high, battery.confidenceReason ?? "")
        XCTAssertTrue(battery.confidenceReason?.contains("de 10 h") == true, battery.confidenceReason ?? "")
    }

    /// B: sono e FC presentes, mas nenhuma VFC hoje → Média com o motivo explícito.
    func testConfidenceScenarioBNoHRVTodayIsMediumWithReason() {
        let now = at(10)
        let hr = heartRate(from: -0.75, to: 10, every: 6) { $0 < 6.75 ? 52 : 74 }
        let raw = rawDay(now: now, hr: hr, hrv: [], sleep: -0.75...6.75)
        let battery = pipeline(raw, history: history(days: 30), carry: 38, now: now).bodyBattery

        XCTAssertEqual(battery.confidenceLevel, .medium)
        XCTAssertTrue(battery.confidenceReason?.contains("VFC") == true, battery.confidenceReason ?? "")

        // Cobertura parcial (FC em ~metade das horas, ex.: relógio tirado de manhã) → Média por cobertura.
        let partialHR = heartRate(from: -0.75, to: 10, every: 6, pauses: [4.0...8.99]) { $0 < 6.75 ? 52 : 74 }
        let partial = pipeline(
            rawDay(now: now, hr: partialHR, hrv: sdnn([-0.2, 2.5, 9.2, 9.6]), sleep: -0.75...6.75),
            history: history(days: 30), carry: 38, now: now
        ).bodyBattery
        XCTAssertEqual(partial.confidenceLevel, .medium)
        XCTAssertTrue(partial.confidenceReason?.contains("Cobertura de FC parcial") == true, partial.confidenceReason ?? "")
    }

    /// C: sem relógio (3 leituras soltas, sem sono, sem saldo de ontem) → Baixa com o motivo.
    func testConfidenceScenarioCNoWatchIsLowWithReason() {
        let now = at(15)
        let hr = [12.1, 12.2, 14.8].map { TimedMetricSample(value: 80, date: at($0), sourceName: "Apple Watch") }
        let raw = rawDay(now: now, hr: hr, sleep: nil, restingHR: nil)
        let battery = pipeline(raw, history: history(days: 30), carry: nil, now: now).bodyBattery

        XCTAssertEqual(battery.confidenceLevel, .low)
        XCTAssertTrue(battery.confidenceReason?.contains("2 de 15 h") == true, battery.confidenceReason ?? "")
    }

    /// O denominador é o tempo DECORRIDO: às 08:00 com relógio no pulso a confiança não cai por "falta" de tarde.
    func testConfidenceUsesElapsedHoursNotFullDay() {
        let now = at(8)
        let hr = heartRate(from: -0.75, to: 8, every: 6) { $0 < 6.75 ? 52 : 70 }
        let raw = rawDay(now: now, hr: hr, hrv: sdnn([-0.2, 2.5, 4.8]), sleep: -0.75...6.75)
        let battery = pipeline(raw, history: history(days: 30), carry: 38, now: now).bodyBattery
        XCTAssertEqual(battery.confidenceLevel, .high, battery.confidenceReason ?? "")

        let coverage = BodyBatteryEngine.hourlyHeartRateCoverage(
            heartRateSamples: hr, blocks: [], from: day, to: now
        )
        XCTAssertEqual(coverage.covered, 8)
        XCTAssertEqual(coverage.expected, 8)
    }

    /// Regressão da causa raiz: carregar 45 min logo ao acordar deixava a manhã inteira em Baixa
    /// ("fora do pulso > 40% do período acordado", denominador minúsculo). Agora é Alta (8 de 8 h com FC).
    func testMorningChargeRightAfterWakingStaysHigh() {
        let now = at(7.75)
        let hr = heartRate(from: -0.75, to: 7.75, every: 6, pauses: [6.83...7.58]) { $0 < 6.75 ? 52 : 74 }
        let raw = rawDay(now: now, hr: hr, hrv: sdnn([-0.2, 2.5, 4.8]), sleep: -0.75...6.75)
        let battery = pipeline(raw, history: history(days: 30), carry: 38, now: now).bodyBattery
        XCTAssertEqual(battery.confidenceLevel, .high, battery.confidenceReason ?? "")
    }

    /// Relógio carregando a noite toda: nunca Alta. Com saldo de ontem é Média (dia medido, sono não);
    /// sem saldo, Baixa — e o motivo diz qual foi.
    func testOvernightChargeIsNeverHigh() {
        let now = at(18)
        let hr = heartRate(from: 7, to: 18, every: 6) { _ in 74 }
        let raw = rawDay(now: now, hr: hr, hrv: sdnn([9, 13, 16]), sleep: nil, restingHR: nil)
        let withCarry = pipeline(raw, history: history(days: 30), carry: 38, now: now).bodyBattery
        XCTAssertEqual(withCarry.confidenceLevel, .medium)
        XCTAssertTrue(withCarry.confidenceReason?.contains("Sem leitura de sono") == true, withCarry.confidenceReason ?? "")

        let withoutCarry = pipeline(raw, history: history(days: 30), carry: nil, now: now).bodyBattery
        XCTAssertEqual(withoutCarry.confidenceLevel, .low)
        XCTAssertTrue(withoutCarry.confidenceReason?.contains("sem saldo de ontem") == true, withoutCarry.confidenceReason ?? "")
    }

    /// Baseline com < 7 noites → Média com "Baseline em calibração (X/7 dias)", nunca Alta forçada.
    func testConfidenceShortBaselineIsMediumWithCalibrationReason() {
        let now = at(10)
        let hr = heartRate(from: -0.75, to: 10, every: 6) { $0 < 6.75 ? 52 : 74 }
        let raw = rawDay(now: now, hr: hr, hrv: sdnn([-0.2, 2.5, 4.8, 8.6]), sleep: -0.75...6.75)
        let battery = pipeline(raw, history: history(days: 3), carry: 38, now: now).bodyBattery

        XCTAssertEqual(battery.confidenceLevel, .medium)
        XCTAssertTrue(battery.confidenceReason?.contains("Baseline em calibração (3/7 dias)") == true, battery.confidenceReason ?? "")
    }

    // MARK: - 2. Dinâmica fisiológica da Bateria

    /// Noite excelente (8h, FC/VFC no baseline) a partir de 25% acorda em ~75–95%; noite ruim (4h30m) sobe pouco.
    func testExcellentNightRechargesMoreThanShortNightAndNeverAutoFills() {
        func wakeLevel(sleep: ClosedRange<Double>) -> (wake: Int, gain: Int) {
            let now = at(12)
            let hr = heartRate(from: sleep.lowerBound, to: 12, every: 5) { sleep.contains($0) ? 51 : 72 }
            let raw = rawDay(now: now, hr: hr, hrv: sdnn([sleep.lowerBound + 1, sleep.lowerBound + 3, 9, 11]), sleep: sleep)
            let battery = pipeline(raw, history: history(days: 30), carry: 25, now: now).bodyBattery
            return (level(battery, atHour: sleep.upperBound) ?? 0, battery.sleepGain)
        }
        let excellent = wakeLevel(sleep: -1.5...6.5)
        let short = wakeLevel(sleep: 2.0...6.5)

        XCTAssertTrue((75...95).contains(excellent.wake), "8h boas a partir de 25% → \(excellent.wake)%")
        XCTAssertTrue((45...70).contains(excellent.gain), "Ganho de 8h → +\(excellent.gain)")
        XCTAssertTrue((20...35).contains(short.gain), "Ganho de 4h30m → +\(short.gain)")
        XCTAssertLessThan(short.wake, excellent.wake - 15)
        XCTAssertLessThan(excellent.wake, 100, "Nunca 100% automático")
    }

    /// 60 min em Z4–Z5 drena bem mais que 30 min de caminhada Z1, sem dupla penalização (treino não soma Stress).
    func testIntenseWorkoutDrainsMoreThanEasyWalkWithoutDoublePenalty() {
        func drain(workoutWindow: ClosedRange<Double>, bpm: Double, kcal: Double) -> (drop: Int, workoutDrain: Int, stressInWorkout: Int, summary: ComputedDaySummary) {
            let now = at(20)
            let w = workout(workoutWindow, avgHR: bpm, kcal: kcal)
            let hr = heartRate(from: -1, to: 20, every: 5) { h in
                if workoutWindow.contains(h) { return bpm }
                return (-1.0...7.0).contains(h) ? 51 : 72
            }
            let raw = rawDay(
                now: now, hr: hr, hrv: sdnn([0.5, 3, 9, 15]), sleep: -1...7, workouts: [w],
                steps: { workoutWindow.contains($0) ? 400 : 30 }
            )
            let summary = pipeline(raw, history: history(days: 30), carry: 40, now: now)
            let battery = summary.bodyBattery
            let before = level(battery, atHour: workoutWindow.lowerBound) ?? 0
            let after = level(battery, atHour: workoutWindow.upperBound) ?? 0
            let stressInWorkout = summary.stress.fiveMinuteBlocks.filter {
                $0.startDate >= w.startDate && $0.startDate < w.endDate && ($0.value ?? 0) > 0
            }.count
            return (before - after, battery.workoutDrain, stressInWorkout, summary)
        }
        let intense = drain(workoutWindow: 17...18, bpm: 172, kcal: 780)
        let walk = drain(workoutWindow: 17...17.5, bpm: 98, kcal: 120)

        XCTAssertTrue((18...30).contains(intense.drop), "60 min Z4–Z5 → −\(intense.drop)")
        XCTAssertTrue((4...8).contains(walk.drop), "30 min Z1 → −\(walk.drop)")
        XCTAssertEqual(intense.stressInWorkout, 0, "Blocos de treino não viram Stress (sem dupla penalização)")
        XCTAssertFalse(intense.summary.stress.blocks.contains {
            $0.startDate >= self.at(17) && $0.startDate < self.at(18) && ($0.value ?? 0) >= 76
        }, "FC 172 bpm no treino nunca é Stress 'Alto'")
    }

    /// Cochilo de 45 min recarrega (+3..+12) e vira evento na timeline.
    func testNapRechargesAndAppearsInTimeline() {
        let now = at(18)
        let hr = heartRate(from: -1, to: 18, every: 5) { h in
            if (-1.0...7.0).contains(h) { return 51 }
            return (14.0...14.75).contains(h) ? 57 : 74
        }
        let raw = rawDay(now: now, hr: hr, hrv: sdnn([0.5, 3, 9, 15]), sleep: -1...7, naps: [14.0...14.75])
        let summary = pipeline(raw, history: history(days: 30), carry: 40, now: now)

        XCTAssertTrue((3...12).contains(summary.bodyBattery.napGain), "Cochilo 45 min → +\(summary.bodyBattery.napGain)")
        XCTAssertTrue(summary.timelineEvents.contains { $0.kind == .nap })
        XCTAssertGreaterThan(level(summary.bodyBattery, atHour: 14.75) ?? 0, level(summary.bodyBattery, atHour: 14.0) ?? 100)
    }

    /// Continuidade D-1 23:59 → D 00:00 e conservação Início + Ganho − Gasto = Atual, sempre em [5, 100].
    func testContinuityAndConservation() {
        let now = at(21)
        let hr = heartRate(from: 0, to: 21, every: 5) { (0.0...7.0).contains($0) ? 51 : 75 }
        let raw = rawDay(now: now, hr: hr, hrv: sdnn([1, 3, 9, 15]), sleep: 0...7)
        let battery = pipeline(raw, history: history(days: 30), carry: 33, now: now).bodyBattery

        XCTAssertEqual(battery.startLevel, 33, "Sem sono antes da meia-noite, o dia começa exatamente no saldo de ontem")
        XCTAssertEqual(battery.timeline.first.map { abs($0.level - 33) <= 2 }, true)
        XCTAssertLessThanOrEqual(abs(battery.startLevel + battery.charged - battery.drained - battery.left), 1)
        XCTAssertEqual(battery.left, battery.timeline.last?.level)
        XCTAssertTrue(battery.timeline.allSatisfy { (5...100).contains($0.level) })
    }

    /// Hoje parte do saldo real de ontem (34%) sem passar por "Ontem", e tudo o que a tela mostra fecha na conta:
    /// início + ganho − gasto = saldo, com as parcelas somando exatamente o ganho e o gasto.
    func testColdStartWithCarryOverClosesExactlyWithEveryPart() {
        let now = at(19)
        let w = workout(17...18, avgHR: 150, kcal: 520)
        let hr = heartRate(from: -0.5, to: 19, every: 5) { h in
            if (17.0...18.0).contains(h) { return 150 }
            if (13.0...13.75).contains(h) { return 57 }
            return h < 6 ? 52 : 76
        }
        let raw = rawDay(
            now: now, hr: hr, hrv: sdnn([0.5, 3, 9, 15]), sleep: -0.5...6, naps: [13.0...13.75], workouts: [w]
        )
        let battery = pipeline(raw, history: history(days: 30), carry: 34, now: now).bodyBattery

        XCTAssertEqual(battery.startLevel, 34)
        XCTAssertLessThan(battery.timeline.map(\.level).max() ?? 100, 99, "6h30m a partir de 34% não enche a bateria")
        XCTAssertEqual(battery.startLevel + battery.charged - battery.drained, battery.left)
        XCTAssertEqual(battery.sleepGain + battery.napGain + battery.restGain, battery.charged)
        XCTAssertEqual(battery.workoutDrain + battery.movementDrain + battery.stressDrain + battery.basalDrain, battery.drained)
        XCTAssertGreaterThan(battery.workoutDrain, 0)
        XCTAssertEqual(battery.topContributors.reduce(0) { $0 + $1.pointsDelta }, battery.charged - battery.drained)
        XCTAssertEqual(battery.balanceEquation, "34 + \(battery.charged) − \(battery.drained) = \(battery.left)%")
    }

    /// Primeiro dia, sem saldo de ontem: a noite leva a no máximo 55–85% conforme a nota, nunca 99%.
    func testFirstDayWithoutHistoryWakesBetween55And85() {
        let now = at(7.5)
        let hr = heartRate(from: -1, to: 7.5, every: 5) { $0 < 7 ? 51 : 70 }
        let raw = rawDay(now: now, hr: hr, hrv: sdnn([0.5, 3]), sleep: -1...7)
        let battery = pipeline(raw, history: [], carry: nil, now: now).bodyBattery
        let wake = level(battery, atHour: 7) ?? 0
        XCTAssertTrue((55...85).contains(wake), "Acordou com \(wake)%")
        XCTAssertNotEqual(battery.confidenceLevel, .high)
    }

    // MARK: - 3. Stress

    /// FC 20/260 bpm e VFC −5/0/350 ms saem na fronteira e não mexem no Stress;
    /// Mín ≤ Média ≤ Pico, Mín ≤ Atual ≤ Pico e Atual = último bloco válido.
    func testStressRejectsOutliersAndKeepsOrdering() throws {
        let now = at(20)
        let hr = heartRate(from: -1, to: 20, every: 5) { h in
            (-1.0...7.0).contains(h) ? 51 : 74 + 12 * sin(h * 1.3)
        }
        let outliers = [9.0, 13.0, 16.0].flatMap { h in
            [20.0, 260.0].map { TimedMetricSample(value: $0, date: at(h + 0.02), sourceName: "Apple Watch") }
        }
        let badHRV = zip([10.0, 11.0, 12.0], [-5.0, 0.0, 350.0]).map {
            TimedMetricSample(value: $1, date: at($0), sourceName: "Apple Watch")
        }
        let hrv = sdnn([0.5, 3, 9, 15])
        let noisyRaw = rawDay(now: now, hr: hr + outliers, hrv: hrv + badHRV, sleep: -1...7)
        XCTAssertEqual(noisyRaw.heartRateSamples.count, hr.count, "20/260 bpm rejeitados")
        XCTAssertEqual(noisyRaw.hrvSamples.count, hrv.count, "−5/0/350 ms rejeitados")

        let clean = pipeline(rawDay(now: now, hr: hr, hrv: hrv, sleep: -1...7), history: history(days: 30), carry: 40, now: now)
        let noisy = pipeline(noisyRaw, history: history(days: 30), carry: 40, now: now)
        XCTAssertEqual(noisy.stress, clean.stress, "Artefatos não mexem no Stress")

        let stress = clean.stress
        let lowest = try XCTUnwrap(stress.lowest)
        let average = try XCTUnwrap(stress.average)
        let current = try XCTUnwrap(stress.current)
        let highest = try XCTUnwrap(stress.highest)
        XCTAssertLessThanOrEqual(lowest, average)
        XCTAssertLessThanOrEqual(average, highest)
        XCTAssertLessThanOrEqual(lowest, current)
        XCTAssertLessThanOrEqual(current, highest)
        XCTAssertEqual(current, stress.blocks.last(where: { $0.value != nil })?.value, "Atual = último bloco válido")
    }

    // MARK: - 4. Sono

    /// inBed + "dormindo" genérico do iPhone sobreposto + estágios do Watch (com duplicata): conta só o Watch,
    /// uma vez, no dia do despertar (23:15 D-1 → 06:45 D), sem o acordar do meio.
    func testSleepDedupPrefersWatchStagesAndCountsOvernightInWakeDay() {
        func s(_ from: Double, _ to: Double, _ stage: RawSleepSampleStage, watch: Bool = true) -> SleepSampleInput {
            SleepSampleInput(startDate: at(from), endDate: at(to), stage: stage, isWatchSource: watch)
        }
        let awakeEnd = 5.0 + 10.0 / 60.0
        let samples = [
            s(-1.0, 7.0, .inBed, watch: false),
            s(-0.75, 6.75, .unspecified, watch: false),
            s(-0.75, 1.0, .core), s(1.0, 2.0, .deep), s(2.0, 4.0, .core),
            s(4.0, 5.0, .rem), s(5.0, awakeEnd, .awake), s(awakeEnd, 6.75, .core),
            s(1.0, 2.0, .deep)
        ]
        let wakeDay = SleepEpisodeClassifier.classify(samples: samples, dayStart: day, dayEnd: at(24), calendar: calendar).primarySummary
        XCTAssertEqual(wakeDay.totalAsleepMinutes, 440, "7h30m − 10 min acordado, sem somar iPhone/duplicatas")
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: wakeDay.totalAsleepMinutes), "7h 20m")
        XCTAssertEqual(wakeDay.remMinutes + wakeDay.coreMinutes + wakeDay.deepMinutes + wakeDay.unspecifiedMinutes, 440)
        XCTAssertEqual(wakeDay.unspecifiedMinutes, 0, "Com estágios do Watch, o genérico do iPhone não entra")

        let previousDay = SleepEpisodeClassifier.classify(samples: samples, dayStart: at(-24), dayEnd: day, calendar: calendar).primarySummary
        XCTAssertEqual(previousDay.totalAsleepMinutes, 0, "A noite não conta no dia em que começou")
    }

    /// 25% dos minutos sem estágio (mesma proporção REM/Profundo no resto) não derruba a nota do sono.
    func testSleepScoreDoesNotPenalizeUnspecifiedMinutes() throws {
        func score(rem: Int, core: Int, deep: Int, unspecified: Int) -> Int? {
            let night = RawSleepSummary(
                totalAsleepMinutes: rem + core + deep + unspecified,
                remMinutes: rem, coreMinutes: core, deepMinutes: deep, unspecifiedMinutes: unspecified,
                awakeMinutes: 15, inBedMinutes: rem + core + deep + unspecified + 15,
                bedtimeStart: at(-1), wakeTimeEnd: at(7),
                selectedSourceDescription: "Apple Watch", rawSampleCount: 30
            )
            let now = at(12)
            let hr = heartRate(from: -1, to: 12, every: 6) { $0 < 7 ? 51 : 70 }
            let raw = rawDay(now: now, hr: hr, hrv: sdnn([0.5, 3, 9]), sleep: -1...7, sleepOverride: night)
            return pipeline(raw, history: history(days: 30), carry: 40, now: now).sleepScore.score
        }
        let staged = try XCTUnwrap(score(rem: 106, core: 278, deep: 96, unspecified: 0))
        let partial = try XCTUnwrap(score(rem: 80, core: 209, deep: 72, unspecified: 119))
        XCTAssertLessThanOrEqual(abs(staged - partial), 1, "Estagiado \(staged) vs 25% sem estágio \(partial)")
    }

    // MARK: - 5. Monitor de Saúde (60 d)

    /// SpO2 97% com histórico 97,5 ± 0,2 fica Normal (faixa de referência 95–100, não ±1 DP de 0,2%);
    /// SDNN e FC de repouso dentro da faixa robusta pessoal também.
    func testVitalsWithTightHistoryStayNormal() throws {
        let now = at(12)
        let hr = heartRate(from: -1, to: 12, every: 6) { $0 < 7 ? 51 : 70 }
        let raw = rawDay(now: now, hr: hr, hrv: sdnn([0.5, 3, 9], ms: 47), sleep: -1...7, restingHR: 57, spo2: 97)
        let baselines = pipeline(raw, history: history(days: 60), carry: 40, now: now).baselines
        let normal: Set<MetricStatus> = [.normal, .optimal]

        let spo2 = try XCTUnwrap(baselines.oxygenSaturationPercent)
        XCTAssertTrue(normal.contains(spo2.status), "SpO2 97% → \(spo2.status)")
        XCTAssertTrue(normal.contains(baselines.hrvSdnnMs.status), "SDNN 47 ms → \(baselines.hrvSdnnMs.status)")
        XCTAssertTrue(normal.contains(baselines.restingHeartRateBpm.status), "FCR 57 → \(baselines.restingHeartRateBpm.status)")
    }

    /// 0, 1 e 2 dias de histórico: nada de NaN/Inf (o JSON do snapshot recusaria) e nunca confiança Alta.
    func testFewHistoryDaysStayFiniteAndNeverHighConfidence() throws {
        let now = at(12)
        let hr = heartRate(from: -1, to: 12, every: 6) { $0 < 7 ? 51 : 70 }
        let raw = rawDay(now: now, hr: hr, hrv: sdnn([0.5, 3, 9]), sleep: -1...7, spo2: 97)
        for days in [0, 1, 2] {
            let samples = history(days: days)
            let summary = pipeline(raw, history: samples, carry: nil, now: now)
            let snapshot = WatchSyncSnapshot.make(
                summary: summary, rawMetrics: raw, journalEntry: nil, hasBiometricData: true,
                themeAccentModeRaw: nil, historySamples: samples, generatedAt: now, calendar: calendar
            )
            XCTAssertNoThrow(try snapshot.encodedJSON(), "\(days) dias")
            let b = summary.baselines
            for baseline in [b.sleepMinutes, b.hrvSdnnMs, b.restingHeartRateBpm, b.respiratoryRate, b.wristTemperatureCelsius] {
                let values = [baseline.mean, baseline.standardDeviation, baseline.lowerBound, baseline.upperBound].compactMap { $0 }
                XCTAssertTrue(values.allSatisfy(\.isFinite), "\(baseline.id) com \(days) dias")
            }
            XCTAssertTrue((5...100).contains(summary.bodyBattery.left))
            XCTAssertNotEqual(summary.bodyBattery.confidenceLevel, .high, "\(days) dias de baseline")
        }
    }

    // MARK: - 6. Biologia

    /// 16 anos saudável → "Abaixo de 18"; 32 anos saudável → ritmo 0,7–1,3x e |Δ| ≤ 10 anos.
    func testBiologyUnder18DisplayAndSafeLimits() {
        let samples = history(days: 120)
        func result(age: Int, waist: Double) -> BiologicalAgeResult {
            BiologicalAgeEngine.compute(
                rawMetrics: nil, summary: nil, history: samples,
                localProfile: BiologyLocalProfile(firstName: "", ageYearsOverride: age, biologicalSexOverride: .male, waistCircumferenceCm: waist),
                phenoAgeInput: nil, calendar: calendar
            )
        }
        let teen = result(age: 16, waist: 72)
        XCTAssertEqual(teen.formattedBiologicalAge, "Abaixo de 18", "16 anos → \(teen.biologicalAgeYears)")

        let adult = result(age: 32, waist: 82)
        XCTAssertTrue((0.7...1.3).contains(adult.paceOfAging), "Ritmo \(adult.paceOfAging)x")
        XCTAssertLessThanOrEqual(abs(adult.deltaYears), 10)
        XCTAssertNotEqual(adult.formattedBiologicalAge, "Abaixo de 18")
        XCTAssertTrue(adult.overviewCapsuleSummary.range(of: #"^\d+ "#, options: .regularExpression) != nil, adult.overviewCapsuleSummary)
    }

    /// A nota de sono de hoje (ou de poucas noites recentes) não vale pela janela de 6 meses:
    /// a idade biológica fica igual à calculada pelas horas dormidas, como nos pontos antigos do gráfico.
    func testBiologySleepScoreOfFewNightsDoesNotStandInForWindow() throws {
        let profile = BiologyLocalProfile(firstName: "", ageYearsOverride: 16, biologicalSexOverride: .male, waistCircumferenceCm: 72)
        func delta(_ samples: [DailyBaselineSample], raw: RawDayMetrics? = nil, summary: ComputedDaySummary? = nil) -> Double {
            BiologicalAgeEngine.compute(
                rawMetrics: raw, summary: summary, history: samples,
                localProfile: profile, phenoAgeInput: nil, calendar: calendar
            ).deltaYears
        }
        let base = delta(history(days: 120))

        // 3 noites recentes com nota 20 de 120: ignoradas.
        let fewBadNights = delta(history(days: 120, sleepScore: { $0 <= 3 ? 20 : nil }))
        XCTAssertEqual(fewBadNights, base, accuracy: 1e-9, "3 noites não podem mudar a média de 120")

        // Hoje com a nota da noite (summary): só a noite de hoje não move o resultado.
        let now = at(9)
        let hr = heartRate(from: -1, to: 9, every: 6) { $0 < 7 ? 51 : 70 }
        let raw = rawDay(now: now, hr: hr, hrv: sdnn([0.5, 3]), sleep: -1...7)
        let summary = pipeline(raw, history: history(days: 30), carry: 40, now: now)
        XCTAssertNotNil(summary.sleepScore.score)
        XCTAssertEqual(
            delta(history(days: 120), raw: raw, summary: summary),
            delta(history(days: 120), raw: raw, summary: nil),
            accuracy: 1e-9,
            "A nota de sono de hoje não pode valer pelos 180 dias"
        )

        // Nota real em todas as noites continua contando (sono ruim de verdade pesa).
        let allBadNights = delta(history(days: 120, sleepScore: { _ in 20 }))
        XCTAssertGreaterThan(allBadNights, base + 0.3)
    }

    /// RMSSD de poucas noites recentes não troca a VFC de SDNN para RMSSD; cobrindo a janela, troca.
    func testBiologyRMSSDOfFewNightsDoesNotSwitchHRVMetric() throws {
        let profile = BiologyLocalProfile(firstName: "", ageYearsOverride: 16, biologicalSexOverride: .male, waistCircumferenceCm: 72)
        func result(_ samples: [DailyBaselineSample]) -> BiologicalAgeResult {
            BiologicalAgeEngine.compute(
                rawMetrics: nil, summary: nil, history: samples,
                localProfile: profile, phenoAgeInput: nil, calendar: calendar
            )
        }
        let base = result(history(days: 120))
        let few = result(history(days: 120, lnRMSSD: { $0 <= 5 ? log(20) : nil }))
        XCTAssertEqual(few.deltaYears, base.deltaYears, accuracy: 1e-9)
        XCTAssertEqual(few.drivers.first { $0.category == .hrv }?.title, "VFC (SDNN)")

        let all = result(history(days: 120, lnRMSSD: { _ in log(40) }))
        XCTAssertEqual(all.drivers.first { $0.category == .hrv }?.title, "VFC (RMSSD)")
    }

    /// Pontos antigos do gráfico usam a idade, o sexo e a cintura do Saúde quando o perfil local não tem.
    func testBiologyRepeatedLatestVO2CountsOnce() {
        let profile = BiologyLocalProfile(firstName: "", ageYearsOverride: 16, biologicalSexOverride: .male, waistCircumferenceCm: 72)
        func delta(_ samples: [DailyBaselineSample]) -> Double {
            BiologicalAgeEngine.compute(
                rawMetrics: nil, summary: nil, history: samples,
                localProfile: profile, phenoAgeInput: nil, calendar: calendar
            ).deltaYears
        }
        // Medições reais: 52 e 50 (há 90 e 60 dias) e 44 (há 5 dias).
        let measured: [Int: Double] = [90: 52, 60: 50, 5: 44]
        let once = delta(history(days: 120, vo2: { measured[$0] }))
        // O app grava a leitura mais recente (44) em cada dia em que foi aberto: não pode pesar mais.
        let stamped = delta(history(days: 120, vo2: { $0 <= 5 ? 44 : measured[$0] }))
        XCTAssertEqual(stamped, once, accuracy: 1e-9, "A mesma medição de VO2max repetida em vários dias conta uma vez só")
    }

    func testBiologyTeenIsNotPenalizedAgainstAdultVO2AndLeanMassReference() {
        func result(age: Int, vo2: Double) -> BiologicalAgeResult {
            let profile = BiologyLocalProfile(firstName: "", ageYearsOverride: age, biologicalSexOverride: .male, waistCircumferenceCm: 72)
            let samples = history(days: 120, vo2: { $0 % 30 == 0 ? vo2 : nil }).map { s in
                DailyBaselineSample(
                    dayKey: s.dayKey, date: s.date, totalSleepMinutes: s.totalSleepMinutes,
                    remMinutes: s.remMinutes, deepMinutes: s.deepMinutes,
                    restingHeartRateBpm: s.restingHeartRateBpm, sleepHeartRateAvgBpm: s.sleepHeartRateAvgBpm,
                    hrvSdnAvgMs: s.hrvSdnAvgMs, respiratoryRateAvg: s.respiratoryRateAvg,
                    wristTemperatureCelsius: s.wristTemperatureCelsius, activeEnergyKcal: s.activeEnergyKcal,
                    dailyTrainingLoad: s.dailyTrainingLoad,
                    vo2MaxMlKgMin: s.vo2MaxMlKgMin, leanBodyMassKg: 48
                )
            }
            return BiologicalAgeEngine.compute(
                rawMetrics: nil, summary: nil, history: samples,
                localProfile: profile, phenoAgeInput: nil, calendar: calendar
            )
        }
        func driver(_ r: BiologicalAgeResult, _ id: String) -> Double? {
            r.drivers.first { $0.id == id }?.impactYears
        }
        // VO2max 44 e 48 kg de massa magra: abaixo da referência de adulto.
        let teen = result(age: 16, vo2: 44)
        XCTAssertLessThanOrEqual(try XCTUnwrap(driver(teen, "driver_vo2max")), 0, "Aos 16, a referência de adulto não envelhece")
        XCTAssertLessThanOrEqual(try XCTUnwrap(driver(teen, "driver_lean_mass")), 0)
        // Adulto com os mesmos números continua sendo cobrado.
        let adult = result(age: 30, vo2: 44)
        XCTAssertGreaterThan(try XCTUnwrap(driver(adult, "driver_vo2max")), 0)
        XCTAssertGreaterThan(try XCTUnwrap(driver(adult, "driver_lean_mass")), 0)
        // Fôlego acima da referência ainda ajuda o adolescente.
        XCTAssertLessThan(try XCTUnwrap(driver(result(age: 16, vo2: 62), "driver_vo2max")), 0)
    }

    func testBiologyTrendProfileFillsMissingFromHealth() {
        let raw = rawDay(now: at(12), hr: [], sleep: nil)
        let filled = BiologyLocalProfile.default.fillingMissing(from: raw)
        XCTAssertEqual(filled.ageYearsOverride, 32)
        XCTAssertEqual(filled.biologicalSexOverride, .male)

        let own = BiologyLocalProfile(firstName: "Ana", ageYearsOverride: 40, biologicalSexOverride: .female, waistCircumferenceCm: 70)
        XCTAssertEqual(own.fillingMissing(from: raw), own, "O perfil local continua valendo")
        XCTAssertEqual(BiologyLocalProfile.default.fillingMissing(from: nil), .default)
    }

    // MARK: - 7. Zonas de FC

    /// Δt com teto de 60 s: lacuna de 20 min não vira 20 min em zona; FC implausível ou fora do treino não entra.
    func testHeartRateZonesAreDeltaTimeWeightedWithMaxGap() {
        let start = at(17)
        let end = at(17.5)
        func sample(_ seconds: Double, _ bpm: Double) -> TimedMetricSample {
            TimedMetricSample(value: bpm, date: start.addingTimeInterval(seconds), sourceName: "Apple Watch")
        }
        let samples = stride(from: 0.0, to: 600.0, by: 5.0).map { sample($0, 152) }
            + [sample(1795, 152), sample(700, 300), sample(-600, 152), sample(2400, 152)]
        let zones = ActivityEngine.computeHeartRateZones(samples: samples, workoutStart: start, workoutEnd: end, maxHeartRateBpm: 190)
        let total = zones.reduce(0.0) { $0 + $1.durationSeconds }

        // 119 × 5 s + lacuna limitada a 60 s + 5 s até o fim do treino.
        XCTAssertEqual(total, 660, accuracy: 0.5)
        let zone = ActivityEngine.classifyZone(bpm: 152, maxHeartRateBpm: 190)
        XCTAssertEqual(zones.first { $0.zone == zone }?.durationSeconds ?? 0, total, accuracy: 0.5)
    }

    // MARK: - 8. Esforço

    /// Dia sem treino com 6.658 passos e 211 kcal ativas → Esforço 10–25%.
    func testNonWorkoutDayStrainIsModest() {
        let now = at(21)
        let hr = heartRate(from: -1, to: 21, every: 6) { $0 < 7 ? 51 : 76 }
        let raw = rawDay(
            now: now, hr: hr, hrv: sdnn([0.5, 3, 9, 15]), sleep: -1...7,
            steps: { (7.0..<21.0).contains($0) ? 40 : 0 }, activeKcal: 211, totalSteps: 6_658
        )
        let strain = pipeline(raw, history: history(days: 30), carry: 40, now: now).dailyStrainPercent
        XCTAssertTrue((10...25).contains(strain), "Esforço \(strain)%")
    }

    // MARK: - 9. Paridade iPhone ↔ Watch e orçamento do snapshot

    /// O Watch recebe exatamente o que o iPhone mostra (confiança e motivo, bateria, sono "Xh YYm", Stress atual,
    /// faixas do Monitor = baselines compartilhados) e o pior caso realista fica < 32 KB.
    func testWatchSnapshotParityAndWorstCaseSize() throws {
        let now = at(21)
        let w = workout(17...18, avgHR: 165, kcal: 700)
        let hr = heartRate(from: -1, to: 21, every: 5, pauses: [12.0...13.5]) { h in
            if (17.0...18.0).contains(h) { return 165 }
            if (14.0...14.75).contains(h) { return 57 }
            return (-1.0...7.0).contains(h) ? 51 : 76
        }
        let samples = history(days: 60)
        let raw = rawDay(
            now: now, hr: hr, hrv: sdnn([0.5, 3, 9, 15]), sleep: -1...7,
            naps: [14.0...14.75], workouts: [w], spo2: 97
        )
        let summary = pipeline(raw, history: samples, carry: 40, now: now)
        let journal = DailyJournalEntry(
            dayKey: summary.dayKey,
            selectedTagIDs: HabitTagDefinition.defaultCatalog.map(\.id),
            note: "",
            updatedAt: now,
            hooperCheckIn: HooperCheckIn(fatigue: 7, stress: 7, soreness: 7, sleepQuality: 7)
        )
        var snapshot = WatchSyncSnapshot.make(
            summary: summary, rawMetrics: raw, journalEntry: journal, hasBiometricData: true,
            themeAccentModeRaw: "californiaSurf", historySamples: samples, generatedAt: now, calendar: calendar
        )

        XCTAssertEqual(snapshot.confidenceBadge, summary.bodyBattery.confidenceLevel.badgeText)
        XCTAssertEqual(snapshot.confidenceReason, summary.bodyBattery.confidenceReason)
        XCTAssertEqual(snapshot.batteryLevel, WatchSyncSnapshot.clampBattery(summary.bodyBattery.left))
        XCTAssertEqual(snapshot.batteryCharged, summary.bodyBattery.charged)
        XCTAssertEqual(snapshot.batteryDrained, summary.bodyBattery.drained)
        XCTAssertEqual(snapshot.formattedSleepDuration, DurationFormatter.formatHoursMinutes(totalMinutes: summary.sleepScore.totalAsleepMinutes))
        XCTAssertEqual(snapshot.currentStress, summary.stress.current)
        XCTAssertEqual(snapshot.restingHRBpm, raw.restingHeartRateBpm)

        let monitorHRV = BaselineEngine.monitorHRV(rawMetrics: raw, baselines: summary.baselines)
        XCTAssertEqual(snapshot.hrvLabel, monitorHRV.label)
        XCTAssertEqual(snapshot.hrvLabel, "VFC (SDNN)", "Só SDNN do HealthKit → rótulo SDNN")
        let hrvHistory = try XCTUnwrap(snapshot.history(for: WatchMetricHistory.hrvID))
        // O payload arredonda a 0,1 ms; a faixa é a mesma do card do iPhone.
        XCTAssertEqual(try XCTUnwrap(hrvHistory.baselineMin), try XCTUnwrap(monitorHRV.baseline.lowerBound), accuracy: 0.05)
        XCTAssertEqual(try XCTUnwrap(hrvHistory.baselineMax), try XCTUnwrap(monitorHRV.baseline.upperBound), accuracy: 0.05)
        let restingHistory = try XCTUnwrap(snapshot.history(for: WatchMetricHistory.restingHRID))
        XCTAssertEqual(restingHistory.title, "FC Repouso")
        XCTAssertEqual(restingHistory.baselineMin, summary.baselines.restingHeartRateBpm.lowerBound)
        XCTAssertEqual(restingHistory.baselineMax, summary.baselines.restingHeartRateBpm.upperBound)

        // Pior caso: o motivo de confiança mais longo que o motor monta.
        snapshot.confidenceReason = "Cobertura de FC parcial hoje (17 de 24 h) • Sem leitura de sono detectada"
        let data = try snapshot.encodedJSON()
        print("AUDIT WatchSyncSnapshot pior caso = \(data.count) bytes")
        XCTAssertLessThan(data.count, 32_768)
        XCTAssertEqual(try WatchSyncSnapshot.decode(from: data), snapshot, "Round-trip Codable")
    }
}
