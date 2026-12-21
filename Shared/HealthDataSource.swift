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
    /// `error` separa "não deu para ler" de "não treinou no período".
    func fetchWorkouts(
        for period: ActivityPeriodFilter,
        referenceDate: Date
    ) async -> (workouts: [RawWorkoutSummary], error: String?)
    func fetchWorkoutDetail(
        for workout: RawWorkoutSummary,
        allLoadedWorkouts: [RawWorkoutSummary],
        maxHeartRateBpm: Int
    ) async -> WorkoutDetailData
    func fetchNightRMSSD(
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (lnRMSSD: Double?, rmssdMs: Double?)
}

extension HealthDataSource {
    func fetchNightRMSSD(
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (lnRMSSD: Double?, rmssdMs: Double?) {
        (nil, nil)
    }
}
