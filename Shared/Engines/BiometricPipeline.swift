import Foundation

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
            targetSleepMinutes: targetSleepMinutes
        )

        let stress = StressEngine.compute(
            rawMetrics: rawMetrics,
            baselines: baselines,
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
            computedAt: now,
            cachedHistoryDaysCount: cachedHistoryDaysCount,
            fetchedHistoryDaysCount: fetchedHistoryDaysCount
        )
    }
}
