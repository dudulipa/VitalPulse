import CoreLocation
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

    private var readTypes: Set<HKObjectType> {
        [
            HKQuantityType(.stepCount),
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.basalEnergyBurned),
            HKQuantityType(.heartRate),
            HKQuantityType(.restingHeartRate),
            HKQuantityType(.heartRateVariabilitySDNN),
            HKQuantityType(.respiratoryRate),
            HKQuantityType(.appleSleepingWristTemperature),
            HKQuantityType(.heartRateRecoveryOneMinute),
            HKCategoryType(.sleepAnalysis),
            HKObjectType.workoutType(),
            HKSeriesType.workoutRoute()
        ]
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

        let typesToShare: Set<HKSampleType> = []
        let typesToRead = readTypes

        do {
            try await store.requestAuthorization(toShare: typesToShare, read: typesToRead)
            return HealthAuthResult(
                isHealthDataAvailable: true,
                requestSucceeded: true,
                errorDescription: nil,
                timestamp: Date()
            )
        } catch {
            return HealthAuthResult(
                isHealthDataAvailable: true,
                requestSucceeded: false,
                errorDescription: Self.formatError(error),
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

        let result = await fetchCumulativeSum(
            store: store,
            quantityType: HKQuantityType(.stepCount),
            unit: .count(),
            startDate: startDate,
            endDate: endDate,
            reportNoDataAsError: true
        )

        return StepsReadResult(
            steps: Int((result.value ?? 0).rounded()),
            startDate: startDate,
            endDate: endDate,
            errorDescription: result.error,
            sourceLabel: "HealthKit (.cumulativeSum)"
        )
    }

    func fetchRawMetrics(for date: Date) async -> RawDayMetrics {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        let nextDayStart = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)
        let dayEnd = calendar.isDateInToday(date) ? Date() : nextDayStart

        let previousDay = calendar.date(byAdding: .day, value: -1, to: dayStart) ?? dayStart.addingTimeInterval(-86_400)
        let sleepStart = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: previousDay)
            ?? dayStart.addingTimeInterval(-6 * 3600)
        let sleepEnd = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: dayStart)
            ?? dayStart.addingTimeInterval(14 * 3600)

        guard HKHealthStore.isHealthDataAvailable(), let store else {
            return RawDayMetrics.unavailable(
                for: dayStart,
                errorMessage: "HealthKit indisponível neste dispositivo."
            )
        }

        async let stepsTask = fetchCumulativeSum(
            store: store,
            quantityType: HKQuantityType(.stepCount),
            unit: .count(),
            startDate: dayStart,
            endDate: dayEnd,
            reportNoDataAsError: false
        )
        async let activeEnergyTask = fetchCumulativeSum(
            store: store,
            quantityType: HKQuantityType(.activeEnergyBurned),
            unit: .kilocalorie(),
            startDate: dayStart,
            endDate: dayEnd,
            reportNoDataAsError: false
        )
        async let basalEnergyTask = fetchCumulativeSum(
            store: store,
            quantityType: HKQuantityType(.basalEnergyBurned),
            unit: .kilocalorie(),
            startDate: dayStart,
            endDate: dayEnd,
            reportNoDataAsError: false
        )
        async let restingHRTask = fetchLatestQuantitySample(
            store: store,
            quantityType: HKQuantityType(.restingHeartRate),
            unit: Self.bpmUnit,
            startDate: dayStart,
            endDate: dayEnd
        )
        async let heartRateTask = fetchHeartRateSummary(
            store: store,
            startDate: dayStart,
            endDate: dayEnd
        )
        async let hrvTask = fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.heartRateVariabilitySDNN),
            unit: .secondUnit(with: .milli),
            startDate: dayStart,
            endDate: dayEnd
        )
        async let sleepTask = fetchSleepSummary(
            store: store,
            windowStart: sleepStart,
            windowEnd: sleepEnd
        )
        async let respiratoryTask = fetchRespiratorySummary(
            store: store,
            dayStart: dayStart,
            dayEnd: dayEnd,
            sleepStart: sleepStart,
            sleepEnd: sleepEnd
        )
        async let wristTempTask = fetchLatestQuantitySample(
            store: store,
            quantityType: HKQuantityType(.appleSleepingWristTemperature),
            unit: .degreeCelsius(),
            startDate: sleepStart,
            endDate: sleepEnd
        )
        async let hrRecoveryTask = fetchLatestQuantitySample(
            store: store,
            quantityType: HKQuantityType(.heartRateRecoveryOneMinute),
            unit: Self.bpmUnit,
            startDate: dayStart,
            endDate: dayEnd
        )
        async let workoutsTask = fetchWorkouts(
            store: store,
            selectedDayStart: dayStart,
            selectedDayEnd: nextDayStart,
            upperBoundDate: dayEnd
        )

        let stepsResult = await stepsTask
        let activeEnergyResult = await activeEnergyTask
        let basalEnergyResult = await basalEnergyTask
        let restingHRResult = await restingHRTask
        let heartRateResult = await heartRateTask
        let hrvResult = await hrvTask
        let sleepResult = await sleepTask
        let respiratoryResult = await respiratoryTask
        let wristTempResult = await wristTempTask
        let hrRecoveryResult = await hrRecoveryTask
        let workoutsResult = await workoutsTask

        var errors: [String: String] = [:]
        if let err = stepsResult.error { errors["Passos"] = err }
        if let err = activeEnergyResult.error { errors["Calorias Ativas"] = err }
        if let err = basalEnergyResult.error { errors["Calorias em Repouso"] = err }
        if let err = restingHRResult.error { errors["FC em Repouso"] = err }
        if let err = heartRateResult.error { errors["Frequência Cardíaca"] = err }
        if let err = hrvResult.error { errors["VFC (SDNN)"] = err }
        if let err = sleepResult.error { errors["Sono"] = err }
        if let err = respiratoryResult.error { errors["Frequência Respiratória"] = err }
        if let err = wristTempResult.error { errors["Temperatura do Pulso"] = err }
        if let err = hrRecoveryResult.error { errors["Recuperação Cardíaca"] = err }
        for (k, v) in workoutsResult.errors {
            errors[k] = v
        }

        return RawDayMetrics(
            date: dayStart,
            steps: stepsResult.value.map { Int($0.rounded()) },
            activeEnergyKcal: activeEnergyResult.value,
            basalEnergyKcal: basalEnergyResult.value,
            restingHeartRateBpm: restingHRResult.value,
            heartRateSummary: heartRateResult.summary,
            hrvSamples: hrvResult.samples,
            sleepSummary: sleepResult.summary,
            respiratoryRateSummary: respiratoryResult.summary,
            wristTemperatureCelsius: wristTempResult.value,
            wristTemperatureDate: wristTempResult.date,
            heartRateRecoveryBpm: hrRecoveryResult.value,
            heartRateRecoveryDate: hrRecoveryResult.date,
            workouts: workoutsResult.dayWorkouts,
            recentWorkouts: workoutsResult.recentWorkouts,
            metricErrors: errors,
            fetchedAt: Date()
        )
    }

    // MARK: - Cumulative Sum Queries

    private func fetchCumulativeSum(
        store: HKHealthStore,
        quantityType: HKQuantityType,
        unit: HKUnit,
        startDate: Date,
        endDate: Date,
        reportNoDataAsError: Bool
    ) async -> (value: Double?, error: String?) {
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: quantityType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error {
                    if !reportNoDataAsError && Self.isNoDataError(error) {
                        continuation.resume(returning: (nil, nil))
                    } else {
                        continuation.resume(returning: (nil, Self.formatError(error)))
                    }
                    return
                }
                let sum = statistics?.sumQuantity()?.doubleValue(for: unit)
                continuation.resume(returning: (sum, nil))
            }
            store.execute(query)
        }
    }

    // MARK: - Quantity Sample Queries

    private func fetchQuantitySamples(
        store: HKHealthStore,
        quantityType: HKQuantityType,
        unit: HKUnit,
        startDate: Date,
        endDate: Date
    ) async -> (samples: [TimedMetricSample], error: String?) {
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: quantityType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in
                if let error {
                    if Self.isNoDataError(error) {
                        continuation.resume(returning: ([], nil))
                    } else {
                        continuation.resume(returning: ([], Self.formatError(error)))
                    }
                    return
                }

                let quantitySamples = (samples as? [HKQuantitySample]) ?? []
                let mapped = quantitySamples.map { sample in
                    TimedMetricSample(
                        id: sample.uuid,
                        value: sample.quantity.doubleValue(for: unit),
                        date: sample.startDate,
                        sourceName: sample.sourceRevision.source.name
                    )
                }
                continuation.resume(returning: (mapped, nil))
            }
            store.execute(query)
        }
    }

    private func fetchLatestQuantitySample(
        store: HKHealthStore,
        quantityType: HKQuantityType,
        unit: HKUnit,
        startDate: Date,
        endDate: Date
    ) async -> (value: Double?, date: Date?, error: String?) {
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: quantityType,
                predicate: predicate,
                limit: 1,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in
                if let error {
                    if Self.isNoDataError(error) {
                        continuation.resume(returning: (nil, nil, nil))
                    } else {
                        continuation.resume(returning: (nil, nil, Self.formatError(error)))
                    }
                    return
                }

                guard let sample = (samples as? [HKQuantitySample])?.first else {
                    continuation.resume(returning: (nil, nil, nil))
                    return
                }
                continuation.resume(
                    returning: (sample.quantity.doubleValue(for: unit), sample.endDate, nil)
                )
            }
            store.execute(query)
        }
    }

    private func fetchHeartRateSummary(
        store: HKHealthStore,
        startDate: Date,
        endDate: Date
    ) async -> (summary: HeartRateDaySummary, error: String?) {
        let result = await fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.heartRate),
            unit: Self.bpmUnit,
            startDate: startDate,
            endDate: endDate
        )

        if let error = result.error {
            return (.empty, error)
        }

        let values = result.samples.map(\.value)
        guard !values.isEmpty else {
            return (.empty, nil)
        }

        let minVal = values.min()
        let maxVal = values.max()
        let avgVal = values.reduce(0, +) / Double(values.count)
        let latestVal = result.samples.first?.value // sorted descending by startDate

        return (
            HeartRateDaySummary(
                minBpm: minVal,
                maxBpm: maxVal,
                avgBpm: avgVal,
                latestBpm: latestVal,
                sampleCount: values.count
            ),
            nil
        )
    }

    private func fetchRespiratorySummary(
        store: HKHealthStore,
        dayStart: Date,
        dayEnd: Date,
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (summary: MetricRangeSummary, error: String?) {
        let windowStart = min(dayStart, sleepStart)
        let windowEnd = max(dayEnd, sleepEnd)

        let result = await fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.respiratoryRate),
            unit: Self.bpmUnit,
            startDate: windowStart,
            endDate: windowEnd
        )

        if let error = result.error {
            return (.empty, error)
        }

        let values = result.samples.map(\.value)
        guard !values.isEmpty else {
            return (.empty, nil)
        }

        let summary = MetricRangeSummary(
            avg: values.reduce(0, +) / Double(values.count),
            min: values.min(),
            max: values.max(),
            sampleCount: values.count
        )
        return (summary, nil)
    }

    // MARK: - Sleep Analysis (Watch Priority + Interval Merging)

    private func fetchSleepSummary(
        store: HKHealthStore,
        windowStart: Date,
        windowEnd: Date
    ) async -> (summary: RawSleepSummary, error: String?) {
        let sleepType = HKCategoryType(.sleepAnalysis)
        let predicate = HKQuery.predicateForSamples(
            withStart: windowStart,
            end: windowEnd,
            options: []
        )
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: sleepType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in
                if let error {
                    if Self.isNoDataError(error) {
                        continuation.resume(returning: (.empty, nil))
                    } else {
                        continuation.resume(returning: (.empty, Self.formatError(error)))
                    }
                    return
                }

                let allSamples = (samples as? [HKCategorySample]) ?? []
                guard !allSamples.isEmpty else {
                    continuation.resume(returning: (.empty, nil))
                    return
                }

                let watchSamples = allSamples.filter { sample in
                    sample.sourceRevision.productType?.hasPrefix("Watch") == true
                }

                let selectedSamples: [HKCategorySample]
                let sourceDescription: String
                if !watchSamples.isEmpty {
                    selectedSamples = watchSamples
                    sourceDescription = "Apple Watch (prioritário)"
                } else {
                    selectedSamples = allSamples
                    sourceDescription = "Todas as fontes (fallback)"
                }

                var remIntervals: [(Date, Date)] = []
                var coreIntervals: [(Date, Date)] = []
                var deepIntervals: [(Date, Date)] = []
                var unspecifiedIntervals: [(Date, Date)] = []
                var awakeIntervals: [(Date, Date)] = []
                var inBedIntervals: [(Date, Date)] = []

                for sample in selectedSamples {
                    let clampedStart = max(sample.startDate, windowStart)
                    let clampedEnd = min(sample.endDate, windowEnd)
                    guard clampedEnd > clampedStart else { continue }
                    let interval = (clampedStart, clampedEnd)

                    guard let stage = HKCategoryValueSleepAnalysis(rawValue: sample.value) else {
                        continue
                    }

                    switch stage {
                    case .asleepREM:
                        remIntervals.append(interval)
                    case .asleepCore:
                        coreIntervals.append(interval)
                    case .asleepDeep:
                        deepIntervals.append(interval)
                    case .asleepUnspecified:
                        unspecifiedIntervals.append(interval)
                    case .awake:
                        awakeIntervals.append(interval)
                    case .inBed:
                        inBedIntervals.append(interval)
                    @unknown default:
                        break
                    }
                }

                let remMinutes = Self.mergedDurationMinutes(remIntervals)
                let coreMinutes = Self.mergedDurationMinutes(coreIntervals)
                let deepMinutes = Self.mergedDurationMinutes(deepIntervals)
                let unspecifiedMinutes = Self.mergedDurationMinutes(unspecifiedIntervals)
                let awakeMinutes = Self.mergedDurationMinutes(awakeIntervals)
                let inBedMinutes = Self.mergedDurationMinutes(inBedIntervals)

                let allAsleepIntervals = remIntervals + coreIntervals + deepIntervals + unspecifiedIntervals
                let totalAsleepMinutes = Self.mergedDurationMinutes(allAsleepIntervals)

                let boundsSource = allAsleepIntervals.isEmpty ? inBedIntervals : allAsleepIntervals
                let bedtimeStart = boundsSource.map(\.0).min()
                let wakeTimeEnd = boundsSource.map(\.1).max()

                let summary = RawSleepSummary(
                    totalAsleepMinutes: totalAsleepMinutes,
                    remMinutes: remMinutes,
                    coreMinutes: coreMinutes,
                    deepMinutes: deepMinutes,
                    unspecifiedMinutes: unspecifiedMinutes,
                    awakeMinutes: awakeMinutes,
                    inBedMinutes: inBedMinutes,
                    bedtimeStart: bedtimeStart,
                    wakeTimeEnd: wakeTimeEnd,
                    selectedSourceDescription: sourceDescription,
                    rawSampleCount: selectedSamples.count
                )
                continuation.resume(returning: (summary, nil))
            }
            store.execute(query)
        }
    }

    private static func mergedDurationMinutes(_ intervals: [(Date, Date)]) -> Int {
        guard !intervals.isEmpty else { return 0 }
        let sorted = intervals.sorted { $0.0 < $1.0 }
        var merged: [(Date, Date)] = []

        for interval in sorted {
            if let last = merged.last, interval.0 <= last.1 {
                merged[merged.count - 1] = (last.0, max(last.1, interval.1))
            } else {
                merged.append(interval)
            }
        }

        let totalSeconds = merged.reduce(0.0) { partial, interval in
            partial + interval.1.timeIntervalSince(interval.0)
        }
        return Int((totalSeconds / 60.0).rounded())
    }

    // MARK: - Workouts & GPS Routes

    private func fetchWorkouts(
        store: HKHealthStore,
        selectedDayStart: Date,
        selectedDayEnd: Date,
        upperBoundDate: Date
    ) async -> (dayWorkouts: [RawWorkoutSummary], recentWorkouts: [RawWorkoutSummary], errors: [String: String]) {
        let calendar = Calendar.current
        let fourteenDaysAgo = calendar.date(byAdding: .day, value: -14, to: selectedDayStart)
            ?? selectedDayStart.addingTimeInterval(-14 * 86_400)
        let queryEnd = max(selectedDayEnd, upperBoundDate)

        let predicate = HKQuery.predicateForSamples(
            withStart: fourteenDaysAgo,
            end: queryEnd,
            options: .strictStartDate
        )
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        let rawFetch: (workouts: [HKWorkout], error: String?) = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in
                if let error {
                    if Self.isNoDataError(error) {
                        continuation.resume(returning: ([], nil))
                    } else {
                        continuation.resume(returning: ([], Self.formatError(error)))
                    }
                    return
                }
                let workouts = (samples as? [HKWorkout]) ?? []
                continuation.resume(returning: (workouts, nil))
            }
            store.execute(query)
        }

        var errors: [String: String] = [:]
        if let err = rawFetch.error {
            errors["Treinos"] = err
            return ([], [], errors)
        }

        let dayHKWorkouts = rawFetch.workouts.filter { workout in
            workout.startDate >= selectedDayStart && workout.startDate < selectedDayEnd
        }
        let recentHKWorkouts = Array(rawFetch.workouts.prefix(5))

        var uniqueByID: [UUID: HKWorkout] = [:]
        for w in dayHKWorkouts + recentHKWorkouts {
            uniqueByID[w.uuid] = w
        }

        var summariesByID: [UUID: RawWorkoutSummary] = [:]
        for (id, workout) in uniqueByID {
            let built = await buildWorkoutSummary(store: store, workout: workout)
            summariesByID[id] = built.summary
            if let routeErr = built.routeError {
                errors["Rota GPS (\(built.summary.activityName))"] = routeErr
            }
        }

        let daySummaries = dayHKWorkouts.compactMap { summariesByID[$0.uuid] }
        let recentSummaries = recentHKWorkouts.compactMap { summariesByID[$0.uuid] }
        return (daySummaries, recentSummaries, errors)
    }

    private func buildWorkoutSummary(
        store: HKHealthStore,
        workout: HKWorkout
    ) async -> (summary: RawWorkoutSummary, routeError: String?) {
        let activeEnergy = workout
            .statistics(for: HKQuantityType(.activeEnergyBurned))?
            .sumQuantity()?
            .doubleValue(for: .kilocalorie())
        let distanceMeters = workout.totalDistance?.doubleValue(for: .meter())

        var avgHR = workout
            .statistics(for: HKQuantityType(.heartRate))?
            .averageQuantity()?
            .doubleValue(for: Self.bpmUnit)
        var maxHR = workout
            .statistics(for: HKQuantityType(.heartRate))?
            .maximumQuantity()?
            .doubleValue(for: Self.bpmUnit)

        if avgHR == nil || maxHR == nil {
            let hrStats = await fetchWorkoutHeartRateFallback(
                store: store,
                startDate: workout.startDate,
                endDate: workout.endDate
            )
            if avgHR == nil { avgHR = hrStats.avg }
            if maxHR == nil { maxHR = hrStats.max }
        }

        let routeResult = await fetchWorkoutRoutePoints(store: store, workout: workout)

        let summary = RawWorkoutSummary(
            id: workout.uuid,
            activityTypeCode: workout.workoutActivityType.rawValue,
            activityName: Self.localizedActivityName(for: workout.workoutActivityType),
            startDate: workout.startDate,
            endDate: workout.endDate,
            durationSeconds: workout.duration,
            activeEnergyKcal: activeEnergy,
            distanceMeters: distanceMeters,
            avgHeartRateBpm: avgHR,
            maxHeartRateBpm: maxHR,
            hasGPSRoute: routeResult.hasRoute,
            routePointCount: routeResult.points.count,
            routePoints: routeResult.points,
            sourceName: workout.sourceRevision.source.name
        )
        return (summary, routeResult.error)
    }

    private func fetchWorkoutHeartRateFallback(
        store: HKHealthStore,
        startDate: Date,
        endDate: Date
    ) async -> (avg: Double?, max: Double?) {
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: HKQuantityType(.heartRate),
                quantitySamplePredicate: predicate,
                options: [.discreteAverage, .discreteMax]
            ) { _, statistics, _ in
                let avg = statistics?.averageQuantity()?.doubleValue(for: Self.bpmUnit)
                let maxVal = statistics?.maximumQuantity()?.doubleValue(for: Self.bpmUnit)
                continuation.resume(returning: (avg, maxVal))
            }
            store.execute(query)
        }
    }

    private final class RouteAccumulator: @unchecked Sendable {
        private let lock = NSLock()
        private var points: [RoutePoint] = []
        private var hasResumed: Bool = false

        func append(_ locations: [CLLocation]) {
            let converted = locations.map { loc in
                RoutePoint(
                    latitude: loc.coordinate.latitude,
                    longitude: loc.coordinate.longitude,
                    altitude: loc.altitude,
                    timestamp: loc.timestamp
                )
            }
            lock.lock()
            points.append(contentsOf: converted)
            lock.unlock()
        }

        func finishOnce(
            error: String?,
            continuation: CheckedContinuation<(points: [RoutePoint], error: String?), Never>
        ) {
            lock.lock()
            guard !hasResumed else {
                lock.unlock()
                return
            }
            hasResumed = true
            let snapshot = points
            lock.unlock()
            continuation.resume(returning: (snapshot, error))
        }
    }

    private func fetchWorkoutRoutePoints(
        store: HKHealthStore,
        workout: HKWorkout
    ) async -> (hasRoute: Bool, points: [RoutePoint], error: String?) {
        let routePredicate = HKQuery.predicateForObjects(from: workout)

        let routesFetch: (routes: [HKWorkoutRoute], error: String?) = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKSeriesType.workoutRoute(),
                predicate: routePredicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    if Self.isNoDataError(error) {
                        continuation.resume(returning: ([], nil))
                    } else {
                        continuation.resume(returning: ([], Self.formatError(error)))
                    }
                    return
                }
                let routes = (samples as? [HKWorkoutRoute]) ?? []
                continuation.resume(returning: (routes, nil))
            }
            store.execute(query)
        }

        if let error = routesFetch.error {
            return (false, [], error)
        }

        guard !routesFetch.routes.isEmpty else {
            return (false, [], nil)
        }

        var allPoints: [RoutePoint] = []
        for route in routesFetch.routes {
            let singleRouteResult: (points: [RoutePoint], error: String?) = await withCheckedContinuation { continuation in
                let accumulator = RouteAccumulator()
                let routeQuery = HKWorkoutRouteQuery(route: route) { _, locationsOrNil, done, errorOrNil in
                    if let errorOrNil {
                        accumulator.finishOnce(
                            error: Self.formatError(errorOrNil),
                            continuation: continuation
                        )
                        return
                    }

                    if let locationsOrNil {
                        accumulator.append(locationsOrNil)
                    }

                    if done {
                        accumulator.finishOnce(error: nil, continuation: continuation)
                    }
                }
                store.execute(routeQuery)
            }

            if let routeError = singleRouteResult.error {
                return (true, allPoints, routeError)
            }
            allPoints.append(contentsOf: singleRouteResult.points)
        }

        return (true, allPoints, nil)
    }

    // MARK: - Helpers

    private static var bpmUnit: HKUnit {
        HKUnit.count().unitDivided(by: .minute())
    }

    private static func isNoDataError(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == HKError.errorDomain && nsError.code == HKError.errorNoData.rawValue
    }

    private static func formatError(_ error: Error) -> String {
        let nsError = error as NSError
        return "\(nsError.domain) (\(nsError.code)): \(nsError.localizedDescription)"
    }

    private static func localizedActivityName(for type: HKWorkoutActivityType) -> String {
        switch type {
        case .running: return "Corrida"
        case .walking: return "Caminhada"
        case .cycling: return "Ciclismo"
        case .traditionalStrengthTraining: return "Musculação"
        case .functionalStrengthTraining: return "Treino Funcional"
        case .swimming: return "Natação"
        case .highIntensityIntervalTraining: return "HIIT"
        case .yoga: return "Yoga"
        case .elliptical: return "Elíptico"
        case .rowing: return "Remo"
        case .hiking: return "Trilha"
        case .coreTraining: return "Core"
        case .pilates: return "Pilates"
        case .soccer: return "Futebol"
        case .tennis: return "Tênis"
        case .stairClimbing: return "Escada"
        case .mixedCardio: return "Cardio Misto"
        case .cooldown: return "Desaquecimento"
        case .other: return "Outro Treino"
        default: return "Treino (\(type.rawValue))"
        }
    }
}
