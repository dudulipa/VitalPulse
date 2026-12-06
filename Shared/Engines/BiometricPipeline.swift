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
            calendar: calendar
        )

        let physiologicalRadar = PhysiologicalRadarEngine.evaluate(
            rawMetrics: rawMetrics,
            baselines: baselines,
            history: history,
            calendar: calendar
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
            computedAt: now,
            cachedHistoryDaysCount: cachedHistoryDaysCount,
            fetchedHistoryDaysCount: fetchedHistoryDaysCount
        )
    }
}
