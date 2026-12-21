import Foundation

/// Orquestrador puro da arquitetura em 5 camadas do VitalPulse:
/// Camada 1/2 (Ingestão + Lipponen-Tarvainen em RawDayMetrics)
/// → Camada 3 (Baselines 7d/60d + Bayes Lifelines + Saturação Parassimpática)
/// → Camada 4 (Fatigue TRIMP + Sleep Score 5 pilares + Stress aHR/EPOC + Body Battery Stock-and-Flow 5m)
/// → Camada 5 (Radar de Sobrecarga 2x2 + Saída Explicável com Confiança e Atribuição).
struct BiometricPipeline: Sendable {
    static func compute(
        rawMetrics: RawDayMetrics,
        history: [DailyBaselineSample],
        previousDayEndingBattery: Int?,
        isMock: Bool,
        targetSleepMinutes: Int = SleepScoreEngine.defaultTargetSleepMinutes,
        allowAwakeMicroRecharge: Bool = false,
        userGoalsMaxHeartRateBpm: Int? = nil,
        cachedHistoryDaysCount: Int = 0,
        fetchedHistoryDaysCount: Int = 0,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> ComputedDaySummary {
        let fatigue = FatigueEngine.compute(
            rawMetrics: rawMetrics,
            history: history,
            userGoalsMaxHeartRateBpm: userGoalsMaxHeartRateBpm,
            calendar: calendar
        )

        let baselines = BaselineEngine.compute(
            rawMetrics: rawMetrics,
            todayDailyLoad: fatigue.dailyLoad,
            history: history,
            calendar: calendar
        )

        let sleepScore = SleepScoreEngine.compute(
            rawMetrics: rawMetrics,
            baselines: baselines,
            targetSleepMinutes: targetSleepMinutes,
            history: history,
            calendar: calendar
        )

        let stress = StressEngine.compute(
            rawMetrics: rawMetrics,
            baselines: baselines,
            userGoalsMaxHeartRateBpm: userGoalsMaxHeartRateBpm,
            now: now,
            calendar: calendar
        )

        let bodyBattery = BodyBatteryEngine.compute(
            rawMetrics: rawMetrics,
            baselines: baselines,
            sleepScore: sleepScore,
            fatigue: fatigue,
            stress: stress,
            previousDayEndingLevel: previousDayEndingBattery,
            allowAwakeMicroRecharge: allowAwakeMicroRecharge,
            userGoalsMaxHeartRateBpm: userGoalsMaxHeartRateBpm,
            calendar: calendar,
            now: now
        )

        let physiologicalRadar = PhysiologicalRadarEngine.evaluate(
            rawMetrics: rawMetrics,
            baselines: baselines,
            history: history,
            calendar: calendar
        )

        let dailyStrainPercent = computeDailyStrainPercent(dailyLoad: fatigue.dailyLoad)
        let timelineEvents = buildDailyTimelineEvents(
            rawMetrics: rawMetrics,
            sleepScore: sleepScore,
            bodyBattery: bodyBattery,
            userGoalsMaxHeartRateBpm: userGoalsMaxHeartRateBpm
        )

        let dayStart = calendar.startOfDay(for: rawMetrics.date)
        return ComputedDaySummary(
            dayKey: DayKey.string(for: dayStart, calendar: calendar),
            date: dayStart,
            isMock: isMock,
            baselines: baselines,
            sleepScore: sleepScore,
            fatigue: fatigue,
            stress: stress,
            bodyBattery: bodyBattery,
            physiologicalRadar: physiologicalRadar,
            timelineEvents: timelineEvents,
            dailyStrainPercent: dailyStrainPercent,
            computedAt: now,
            cachedHistoryDaysCount: cachedHistoryDaysCount,
            fetchedHistoryDaysCount: fetchedHistoryDaysCount
        )
    }

    static func computeDailyStrainPercent(dailyLoad: Double) -> Int {
        guard dailyLoad.isFinite, dailyLoad > 0 else { return 0 }
        let normalized = 100.0 * (1.0 - exp(-dailyLoad / 85.0))
        return min(100, max(0, Int(normalized.rounded())))
    }

    static func buildDailyTimelineEvents(
        rawMetrics: RawDayMetrics,
        sleepScore: SleepScoreResult,
        bodyBattery: BodyBatteryResult,
        userGoalsMaxHeartRateBpm: Int?
    ) -> [DailyTimelineEvent] {
        var events: [DailyTimelineEvent] = []

        // 1. Sono Principal
        let sleep = rawMetrics.sleepSummary
        if sleep.totalAsleepMinutes > 0 {
            let start = sleep.bedtimeStart ?? rawMetrics.date
            let end = sleep.wakeTimeEnd ?? start.addingTimeInterval(Double(sleep.totalAsleepMinutes) * 60.0)
            events.append(
                DailyTimelineEvent(
                    id: "primary-sleep-\(Int(start.timeIntervalSince1970))",
                    kind: .primarySleep,
                    title: "Sono Principal",
                    startDate: start,
                    endDate: end,
                    displayTimeDate: end,
                    durationMinutes: sleep.totalAsleepMinutes,
                    scoreOrStrainPercent: sleepScore.score,
                    activeCaloriesKcal: nil,
                    batteryDelta: bodyBattery.sleepGain,
                    symbolName: "moon.stars.fill",
                    workoutID: nil,
                    detailSubtitle: sleep.selectedSourceDescription
                )
            )
        }

        // 2. Treinos do dia
        let rhrRef = rawMetrics.nightRecovery?.nightLowest30mHRBpm ?? rawMetrics.restingHeartRateBpm ?? 58.0
        let hrMax = rawMetrics.biometricProfile.effectiveMaxHeartRate(userGoalsMaxHeartRateBpm: userGoalsMaxHeartRateBpm)
        for workout in rawMetrics.workouts {
            let mins = max(1, Int((workout.durationSeconds / 60.0).rounded()))
            let trimp = FatigueEngine.computeWorkoutTRIMP(
                workout: workout,
                heartRateSamples: rawMetrics.heartRateSamples,
                fiveMinuteBlocks: rawMetrics.fiveMinuteBlocks,
                restingHeartRateBpm: rhrRef,
                maxHeartRateBpm: hrMax,
                biologicalSex: rawMetrics.biometricProfile.biologicalSex
            ).totalLoad
            // Mesma curva do Esforço do dia: um treino nunca mostra mais esforço que o dia em que aconteceu.
            let strainPct = computeDailyStrainPercent(dailyLoad: trimp)
            // Só o que a Bateria descontou de verdade: um valor estimado aqui não fecharia com o total gasto.
            let drain = bodyBattery.workoutDrainsByID[workout.id] ?? 0
            events.append(
                DailyTimelineEvent(
                    id: "workout-\(workout.id.uuidString)",
                    kind: .workout,
                    title: workout.activityName,
                    startDate: workout.startDate,
                    endDate: workout.endDate,
                    displayTimeDate: workout.startDate,
                    durationMinutes: mins,
                    scoreOrStrainPercent: strainPct,
                    activeCaloriesKcal: workout.activeEnergyKcal.map { Int($0.rounded()) },
                    batteryDelta: -drain,
                    symbolName: workout.sportSymbolName,
                    workoutID: workout.id,
                    detailSubtitle: workout.hasGPSRoute ? "GPS" : "Indoor"
                )
            )
        }

        // 3. Cochilos (Naps) com recarga positiva real da Bateria Corporal
        for nap in bodyBattery.naps {
            events.append(
                DailyTimelineEvent(
                    id: "nap-\(nap.id.uuidString)",
                    kind: .nap,
                    title: "Cochilo",
                    startDate: nap.startDate,
                    endDate: nap.endDate,
                    displayTimeDate: nap.startDate,
                    durationMinutes: nap.durationMinutes,
                    scoreOrStrainPercent: nil,
                    activeCaloriesKcal: nil,
                    batteryDelta: max(0, nap.batteryGain),
                    symbolName: "moon.fill",
                    workoutID: nil,
                    detailSubtitle: nap.averageHR.map { "FC média \(Int($0.rounded())) bpm" } ?? "Recarga vespertina"
                )
            )
        }

        // Mais recente no topo para a Timeline de impactos
        return events.sorted { lhs, rhs in
            if lhs.displayTimeDate != rhs.displayTimeDate {
                return lhs.displayTimeDate > rhs.displayTimeDate
            }
            return lhs.id < rhs.id
        }
    }
}
