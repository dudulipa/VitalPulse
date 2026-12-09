import Foundation
import XCTest
@testable import VitalPulse

final class NapBodyBatteryTests: XCTestCase {

    private var brCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: -3 * 3600) ?? .current
        return cal
    }

    private func makeDayAnchor() -> (dayStart: Date, dayEnd: Date, evalNow: Date) {
        let cal = brCalendar
        let comps = DateComponents(year: 2026, month: 12, day: 8, hour: 0, minute: 0, second: 0)
        let dayStart = cal.date(from: comps)!
        let evalNow = cal.date(byAdding: .hour, value: 20, to: dayStart)!
        let dayEnd = evalNow
        return (dayStart, dayEnd, evalNow)
    }

    private func makeSyntheticHistory(endingAt dayStart: Date, days: Int = 30) -> [DailyBaselineSample] {
        let cal = brCalendar
        return stride(from: days, through: 1, by: -1).compactMap { offset in
            guard let date = cal.date(byAdding: .day, value: -offset, to: dayStart) else { return nil }
            let key = DayKey.string(for: date, calendar: cal)
            return DailyBaselineSample(
                dayKey: key,
                date: date,
                totalSleepMinutes: 450,
                remMinutes: 100,
                deepMinutes: 85,
                restingHeartRateBpm: 56.0,
                sleepHeartRateAvgBpm: 53.0,
                hrvSdnAvgMs: 60.0,
                respiratoryRateAvg: 14.5,
                wristTemperatureCelsius: 36.2,
                activeEnergyKcal: 620.0,
                dailyTrainingLoad: 38.0,
                steps: 8500,
                workoutMinutes: 40,
                workoutCount: 1,
                nightLnSDNN: log(60.0),
                nightLowest30mHRBpm: 50.0,
                sleepEfficiency: 0.91,
                batteryEndOfDay: 36
            )
        }
    }

    /// Constrói um dia completo com:
    /// - Sono Principal noturno (23:00 do dia anterior → 06:30, 7h 30m)
    /// - Treino matinal (08:00 → 08:50, 50 min, FC 152 bpm)
    /// - Cochilo à tarde de exatamente 45 min (15:00 → 15:45) no estágio solicitado (`asleepUnspecified` ou `asleepCore`)
    private func buildFullDayScenario(
        napStage: RawSleepSampleStage,
        withMicroInterruption: Bool = false
    ) -> (raw: RawDayMetrics, classification: SleepEpisodeClassification, evalNow: Date, napStart: Date, napEnd: Date) {
        let cal = brCalendar
        let (dayStart, dayEnd, evalNow) = makeDayAnchor()

        let primaryStart = cal.date(byAdding: .hour, value: -1, to: dayStart)! // ontem 23:00
        let primaryEnd = cal.date(byAdding: .minute, value: 6 * 60 + 30, to: dayStart)! // hoje 06:30
        let workoutStart = cal.date(byAdding: .hour, value: 8, to: dayStart)!
        let workoutEnd = cal.date(byAdding: .minute, value: 8 * 60 + 50, to: dayStart)!
        let napStart = cal.date(byAdding: .hour, value: 15, to: dayStart)!
        let napEnd: Date

        var sleepSamples: [SleepSampleInput] = [
            SleepSampleInput(startDate: primaryStart, endDate: cal.date(byAdding: .minute, value: 150, to: primaryStart)!, stage: .core),
            SleepSampleInput(startDate: cal.date(byAdding: .minute, value: 150, to: primaryStart)!, endDate: cal.date(byAdding: .minute, value: 240, to: primaryStart)!, stage: .deep),
            SleepSampleInput(startDate: cal.date(byAdding: .minute, value: 240, to: primaryStart)!, endDate: cal.date(byAdding: .minute, value: 340, to: primaryStart)!, stage: .rem),
            SleepSampleInput(startDate: cal.date(byAdding: .minute, value: 340, to: primaryStart)!, endDate: primaryEnd, stage: .core)
        ]

        if withMicroInterruption {
            // 20 min dormindo + 10 min acordado (< 15 min, deve unir!) + 25 min dormindo = 45 min exatos de sono no cochilo
            let seg1End = cal.date(byAdding: .minute, value: 20, to: napStart)!
            let seg2Start = cal.date(byAdding: .minute, value: 30, to: napStart)!
            napEnd = cal.date(byAdding: .minute, value: 55, to: napStart)!
            sleepSamples.append(SleepSampleInput(startDate: napStart, endDate: seg1End, stage: napStage))
            sleepSamples.append(SleepSampleInput(startDate: seg1End, endDate: seg2Start, stage: .awake))
            sleepSamples.append(SleepSampleInput(startDate: seg2Start, endDate: napEnd, stage: napStage))
        } else {
            napEnd = cal.date(byAdding: .minute, value: 45, to: napStart)!
            sleepSamples.append(SleepSampleInput(startDate: napStart, endDate: napEnd, stage: napStage))
        }

        // Amostras de FC para 20h do dia (baixa no sono e no cochilo, alta no treino)
        var hrSamples: [TimedMetricSample] = []
        var blocks: [FiveMinuteActivityBlock] = []
        let totalSlots = 20 * 12 // 00:00 até 20:00 (240 blocos de 5 min)

        let workout = RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: workoutStart,
            endDate: workoutEnd,
            durationSeconds: 50 * 60,
            activeEnergyKcal: 480,
            distanceMeters: 7800,
            avgHeartRateBpm: 152,
            maxHeartRateBpm: 174,
            hasGPSRoute: true,
            routePointCount: 0,
            routePoints: [],
            sourceName: "Apple Watch"
        )

        for slot in 0..<totalSlots {
            let blockStart = dayStart.addingTimeInterval(Double(slot) * 300.0)
            let blockEnd = blockStart.addingTimeInterval(300.0)
            let inPrimarySleep = blockStart < primaryEnd
            let inWorkout = blockStart >= workoutStart && blockStart < workoutEnd
            let inNap = blockStart >= napStart && blockStart < napEnd

            let hr: Double
            let steps: Int
            let sleepStage: SleepBlockStage?
            if inPrimarySleep {
                hr = 52.0
                steps = 0
                sleepStage = .core
            } else if inWorkout {
                hr = 152.0
                steps = 750
                sleepStage = nil
            } else if inNap {
                hr = 55.0
                steps = 0
                sleepStage = napStage.blockStage
            } else {
                hr = 74.0
                steps = 45
                sleepStage = nil
            }

            hrSamples.append(TimedMetricSample(value: hr, date: blockStart.addingTimeInterval(150), sourceName: "Apple Watch"))
            blocks.append(
                FiveMinuteActivityBlock(
                    index: slot,
                    startDate: blockStart,
                    endDate: blockEnd,
                    avgHeartRateBpm: hr,
                    steps: steps,
                    isSleep: inPrimarySleep || inNap,
                    isWorkout: inWorkout,
                    sleepStage: sleepStage,
                    isNapCharging: inNap
                )
            )
        }

        let classification = SleepEpisodeClassifier.classify(
            samples: sleepSamples,
            dayStart: dayStart,
            dayEnd: dayEnd,
            heartRateSamples: hrSamples,
            isMock: true,
            calendar: cal
        )

        let raw = RawDayMetrics(
            date: dayStart,
            steps: 9400,
            activeEnergyKcal: 760.0,
            basalEnergyKcal: 1720.0,
            restingHeartRateBpm: 55.0,
            heartRateSummary: HeartRateDaySummary(
                minBpm: 49.0,
                maxBpm: 174.0,
                avgBpm: 72.0,
                latestBpm: 72.0,
                sampleCount: hrSamples.count
            ),
            heartRateSamples: hrSamples,
            sleepHeartRateAvgBpm: 52.0,
            hrvSamples: [TimedMetricSample(value: 64.0, date: primaryEnd, sourceName: "Apple Watch")],
            sleepSummary: classification.primarySummary,
            respiratoryRateSummary: MetricRangeSummary(avg: 14.3, min: 13.4, max: 15.6, sampleCount: 18),
            wristTemperatureCelsius: 36.2,
            wristTemperatureDate: primaryEnd,
            heartRateRecoveryBpm: 32.0,
            heartRateRecoveryDate: workoutEnd,
            workouts: [workout],
            recentWorkouts: [workout],
            metricErrors: [:],
            fetchedAt: evalNow,
            fiveMinuteBlocks: blocks,
            nightRecovery: nil,
            biometricProfile: BiometricProfile(biologicalSex: .male, ageYears: 32, maxHeartRateBpm: 191),
            naps: classification.naps,
            oxygenSaturationPercent: 97.2,
            vo2MaxMlKgMin: 48.0,
            leanBodyMassKg: 58.0,
            waistCircumferenceCm: 84.0,
            appleExerciseMinutes: 50.0
        )

        return (raw, classification, evalNow, napStart, napEnd)
    }

    // MARK: - 1. Cochilo à tarde de 45 min em asleepUnspecified

    func testAfternoonNap45MinUnspecifiedRechargesBatteryAndAppearsInTimeline() throws {
        let cal = brCalendar
        let (dayStart, _, _) = makeDayAnchor()
        let history = makeSyntheticHistory(endingAt: dayStart)
        let scenario = buildFullDayScenario(napStage: .unspecified)

        // 1) Classificador detecta cochilo de exatamente 0h 45m sem corromper o sono principal
        XCTAssertEqual(scenario.classification.naps.count, 1)
        XCTAssertEqual(scenario.classification.naps.first?.formattedDuration, "0h 45m")
        XCTAssertEqual(scenario.classification.naps.first?.durationMinutes, 45)
        XCTAssertEqual(scenario.classification.primarySummary.totalAsleepMinutes, 450)

        let summary = BiometricPipeline.compute(
            rawMetrics: scenario.raw,
            history: history,
            previousDayEndingBattery: 32,
            isMock: true,
            now: scenario.evalNow,
            calendar: cal
        )

        // 2) Bateria Corporal sobe estritamente durante o cochilo
        let nap = try XCTUnwrap(summary.bodyBattery.naps.first)
        XCTAssertEqual(nap.formattedDuration, "0h 45m")
        XCTAssertGreaterThan(nap.batteryGain, 0, "Cochilo em asleepUnspecified deve gerar ganho positivo na Bateria Corporal")

        let pointsBeforeNap = summary.bodyBattery.timeline.filter { $0.timestamp <= scenario.napStart }
        let pointsAtEndOfNap = summary.bodyBattery.timeline.filter { $0.timestamp >= scenario.napStart && $0.timestamp <= scenario.napEnd }
        let batteryBeforeNap = try XCTUnwrap(pointsBeforeNap.last?.level)
        let batteryAfterNap = try XCTUnwrap(pointsAtEndOfNap.last?.level)

        XCTAssertGreaterThan(
            batteryAfterNap,
            batteryBeforeNap,
            "Bateria após cochilo (\(batteryAfterNap)) deve ser estritamente maior que antes (\(batteryBeforeNap))"
        )
        XCTAssertTrue(
            pointsAtEndOfNap.contains(where: \.isNapCharging),
            "Os pontos da curva durante o cochilo devem estar marcados com isNapCharging = true"
        )

        // 3) Evento de cochilo aparece na lista de DailyTimelineEvent do dia
        let napEvents = summary.timelineEvents.filter { $0.kind == .nap }
        XCTAssertEqual(napEvents.count, 1)
        XCTAssertEqual(napEvents.first?.formattedDuration, "0h 45m")
        XCTAssertGreaterThan(napEvents.first?.batteryDelta ?? 0, 0)

        // 4) Série do gráfico inclui banda do cochilo e faixa de recarga ⚡
        let chartSeries = ChartSeriesBuilder.buildTimeline(summary: summary, rawMetrics: scenario.raw, calendar: cal)
        XCTAssertEqual(chartSeries.napIntervals.count, 1)
        XCTAssertTrue(
            chartSeries.chargingIntervals.contains(where: { $0.startHour >= 14.5 && $0.endHour <= 16.5 }),
            "A barra inferior de recarga ⚡ deve incluir o intervalo do cochilo da tarde"
        )
    }

    // MARK: - 2. Cochilo à tarde de 45 min em asleepCore + união de micro-interrupção < 15 min

    func testAfternoonNap45MinCoreWithMicroInterruptionRechargesBatteryAndAppearsInTimeline() throws {
        let cal = brCalendar
        let (dayStart, _, _) = makeDayAnchor()
        let history = makeSyntheticHistory(endingAt: dayStart)
        let scenario = buildFullDayScenario(napStage: .core, withMicroInterruption: true)

        XCTAssertEqual(scenario.classification.naps.count, 1, "Micro-interrupção de 10 min (< 15 min) deve unir em 1 único cochilo")
        XCTAssertEqual(scenario.classification.naps.first?.formattedDuration, "0h 45m")

        let summary = BiometricPipeline.compute(
            rawMetrics: scenario.raw,
            history: history,
            previousDayEndingBattery: 30,
            isMock: true,
            now: scenario.evalNow,
            calendar: cal
        )

        let nap = try XCTUnwrap(summary.bodyBattery.naps.first)
        XCTAssertEqual(nap.formattedDuration, "0h 45m")
        XCTAssertGreaterThan(nap.batteryGain, 0)

        let batteryBeforeNap = try XCTUnwrap(summary.bodyBattery.timeline.filter { $0.timestamp <= scenario.napStart }.last?.level)
        let batteryAfterNap = try XCTUnwrap(summary.bodyBattery.timeline.filter { $0.timestamp >= scenario.napStart && $0.timestamp <= scenario.napEnd }.last?.level)
        XCTAssertGreaterThan(batteryAfterNap, batteryBeforeNap)

        let napEvents = summary.timelineEvents.filter { $0.kind == .nap }
        XCTAssertEqual(napEvents.count, 1)
        XCTAssertEqual(napEvents.first?.formattedDuration, "0h 45m")
        XCTAssertGreaterThan(napEvents.first?.batteryDelta ?? 0, 0)

        // Também confirma presença de Sono Principal e Treino na mesma timeline
        XCTAssertTrue(summary.timelineEvents.contains(where: { $0.kind == .primarySleep }))
        XCTAssertTrue(summary.timelineEvents.contains(where: { $0.kind == .workout }))
    }

    // MARK: - 3. inBed puro sem sono NÃO deve criar cochilo

    func testPureInBedAfternoonDoesNotCreateNap() {
        let cal = brCalendar
        let (dayStart, dayEnd, _) = makeDayAnchor()
        let primaryStart = cal.date(byAdding: .hour, value: -1, to: dayStart)!
        let primaryEnd = cal.date(byAdding: .hour, value: 6, to: dayStart)!
        let restStart = cal.date(byAdding: .hour, value: 15, to: dayStart)!
        let restEnd = cal.date(byAdding: .minute, value: 15 * 60 + 50, to: dayStart)!

        let samples: [SleepSampleInput] = [
            SleepSampleInput(startDate: primaryStart, endDate: primaryEnd, stage: .core),
            SleepSampleInput(startDate: restStart, endDate: restEnd, stage: .inBed)
        ]

        let result = SleepEpisodeClassifier.classify(
            samples: samples,
            dayStart: dayStart,
            dayEnd: dayEnd,
            calendar: cal
        )

        XCTAssertTrue(result.naps.isEmpty, "inBed puro à tarde sem sono não pode ser contabilizado como cochilo")
        XCTAssertEqual(result.primarySummary.totalAsleepMinutes, 420)
    }
}
