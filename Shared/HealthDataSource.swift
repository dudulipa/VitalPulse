import Foundation

struct HealthAuthResult: Sendable {
    let isHealthDataAvailable: Bool
    let requestSucceeded: Bool
    let errorDescription: String?
    let timestamp: Date
}

struct StepsReadResult: Sendable {
    let steps: Int
    let startDate: Date
    let endDate: Date
    let errorDescription: String?
    let sourceLabel: String
}

protocol HealthDataSource: Sendable {
    var isMock: Bool { get }
    func requestAuthorization() async -> HealthAuthResult
    func fetchTodaySteps() async -> StepsReadResult
    func fetchRawMetrics(for date: Date) async -> RawDayMetrics
    func fetchBaselineHistory(endingAt date: Date, days: Int) async -> [DailyBaselineSample]
    func fetchWorkouts(for period: ActivityPeriodFilter, referenceDate: Date) async -> [RawWorkoutSummary]
    func fetchWorkoutDetail(
        for workout: RawWorkoutSummary,
        allLoadedWorkouts: [RawWorkoutSummary],
        maxHeartRateBpm: Int
    ) async -> WorkoutDetailData
    func fetchNightRMSSD(
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (lnRMSSD: Double?, rmssdMs: Double?)
    func fetchNightRMSSDAnalysis(
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (lnRMSSD: Double?, rmssdMs: Double?, artifactRatio: Double?, isHighAnomalyFlagged: Bool)
}

extension HealthDataSource {
    func fetchNightRMSSD(
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (lnRMSSD: Double?, rmssdMs: Double?) {
        (nil, nil)
    }

    func fetchNightRMSSDAnalysis(
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (lnRMSSD: Double?, rmssdMs: Double?, artifactRatio: Double?, isHighAnomalyFlagged: Bool) {
        let base = await fetchNightRMSSD(sleepStart: sleepStart, sleepEnd: sleepEnd)
        return (base.lnRMSSD, base.rmssdMs, nil, false)
    }
}
