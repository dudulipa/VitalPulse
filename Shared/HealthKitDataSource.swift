import Foundation
import HealthKit

final class HealthKitDataSource: HealthDataSource, @unchecked Sendable {
    let isMock: Bool = false

    private let store: HKHealthStore?

    init() {
        if HKHealthStore.isHealthDataAvailable() {
            self.store = HKHealthStore()
        } else {
            self.store = nil
        }
    }

    func requestAuthorization() async -> HealthAuthResult {
        let now = Date()
        guard HKHealthStore.isHealthDataAvailable(), let store else {
            return HealthAuthResult(
                isHealthDataAvailable: false,
                requestSucceeded: false,
                errorDescription: "HealthKit indisponível neste dispositivo.",
                timestamp: now
            )
        }

        let stepType = HKQuantityType(.stepCount)
        let typesToShare: Set<HKSampleType> = []
        let typesToRead: Set<HKObjectType> = [stepType]

        do {
            try await store.requestAuthorization(toShare: typesToShare, read: typesToRead)
            return HealthAuthResult(
                isHealthDataAvailable: true,
                requestSucceeded: true,
                errorDescription: nil,
                timestamp: Date()
            )
        } catch {
            let nsError = error as NSError
            let formattedError = "\(nsError.domain) (\(nsError.code)): \(nsError.localizedDescription)"
            return HealthAuthResult(
                isHealthDataAvailable: true,
                requestSucceeded: false,
                errorDescription: formattedError,
                timestamp: Date()
            )
        }
    }

    func fetchTodaySteps() async -> StepsReadResult {
        let endDate = Date()
        let startDate = Calendar.current.startOfDay(for: endDate)

        guard HKHealthStore.isHealthDataAvailable(), let store else {
            return StepsReadResult(
                steps: 0,
                startDate: startDate,
                endDate: endDate,
                errorDescription: "HealthKit indisponível neste dispositivo.",
                sourceLabel: "HealthKit (indisponível)"
            )
        }

        let stepType = HKQuantityType(.stepCount)
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error {
                    let nsError = error as NSError
                    let formattedError = "\(nsError.domain) (\(nsError.code)): \(nsError.localizedDescription)"
                    continuation.resume(
                        returning: StepsReadResult(
                            steps: 0,
                            startDate: startDate,
                            endDate: endDate,
                            errorDescription: formattedError,
                            sourceLabel: "HealthKit (.cumulativeSum)"
                        )
                    )
                    return
                }

                let total = statistics?.sumQuantity()?.doubleValue(for: HKUnit.count()) ?? 0
                continuation.resume(
                    returning: StepsReadResult(
                        steps: Int(total.rounded()),
                        startDate: startDate,
                        endDate: endDate,
                        errorDescription: nil,
                        sourceLabel: "HealthKit (.cumulativeSum)"
                    )
                )
            }

            store.execute(query)
        }
    }
}
