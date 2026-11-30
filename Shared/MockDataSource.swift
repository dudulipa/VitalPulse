import Foundation

struct MockDataSource: HealthDataSource {
    let isMock: Bool = true

    func requestAuthorization() async -> HealthAuthResult {
        HealthAuthResult(
            isHealthDataAvailable: true,
            requestSucceeded: true,
            errorDescription: nil,
            timestamp: Date()
        )
    }

    func fetchTodaySteps() async -> StepsReadResult {
        let endDate = Date()
        let startDate = Calendar.current.startOfDay(for: endDate)

        return StepsReadResult(
            steps: 6420,
            startDate: startDate,
            endDate: endDate,
            errorDescription: nil,
            sourceLabel: "Mock (dados sintéticos)"
        )
    }
}
