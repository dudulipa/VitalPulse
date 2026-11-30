import Foundation

enum DayKey {
    static func string(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let year = comps.year ?? 1970
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }
}

struct RoutePoint: Sendable, Codable, Equatable {
    let latitude: Double
    let longitude: Double
    let altitude: Double
    let timestamp: Date
}

struct TimedMetricSample: Sendable, Codable, Identifiable, Equatable {
    let id: UUID
    let value: Double
    let date: Date
    let sourceName: String

    init(id: UUID = UUID(), value: Double, date: Date, sourceName: String) {
        self.id = id
        self.value = value
        self.date = date
        self.sourceName = sourceName
    }
}

struct HeartRateDaySummary: Sendable, Codable, Equatable {
    let minBpm: Double?
    let maxBpm: Double?
    let avgBpm: Double?
    let latestBpm: Double?
    let sampleCount: Int

    static let empty = HeartRateDaySummary(
        minBpm: nil,
        maxBpm: nil,
        avgBpm: nil,
        latestBpm: nil,
        sampleCount: 0
    )
}

struct MetricRangeSummary: Sendable, Codable, Equatable {
    let avg: Double?
    let min: Double?
    let max: Double?
    let sampleCount: Int

    static let empty = MetricRangeSummary(
        avg: nil,
        min: nil,
        max: nil,
        sampleCount: 0
    )
}

struct RawSleepSummary: Sendable, Codable, Equatable {
    let totalAsleepMinutes: Int
    let remMinutes: Int
    let coreMinutes: Int
    let deepMinutes: Int
    let unspecifiedMinutes: Int
    let awakeMinutes: Int
    let inBedMinutes: Int
    let bedtimeStart: Date?
    let wakeTimeEnd: Date?
    let selectedSourceDescription: String
    let rawSampleCount: Int

    static let empty = RawSleepSummary(
        totalAsleepMinutes: 0,
        remMinutes: 0,
        coreMinutes: 0,
        deepMinutes: 0,
        unspecifiedMinutes: 0,
        awakeMinutes: 0,
        inBedMinutes: 0,
        bedtimeStart: nil,
        wakeTimeEnd: nil,
        selectedSourceDescription: "Sem registros na janela",
        rawSampleCount: 0
    )

    var formattedTotalAsleep: String {
        Self.formatDuration(minutes: totalAsleepMinutes)
    }

    static func formatDuration(minutes: Int) -> String {
        DurationFormatter.formatHoursMinutes(totalMinutes: minutes)
    }
}

struct RawWorkoutSummary: Sendable, Codable, Identifiable, Equatable {
    let id: UUID
    let activityTypeCode: UInt
    let activityName: String
    let startDate: Date
    let endDate: Date
    let durationSeconds: Double
    let activeEnergyKcal: Double?
    let distanceMeters: Double?
    let avgHeartRateBpm: Double?
    let maxHeartRateBpm: Double?
    let hasGPSRoute: Bool
    let routePointCount: Int
    let routePoints: [RoutePoint]
    let sourceName: String

    var formattedDuration: String {
        RawSleepSummary.formatDuration(minutes: Int((durationSeconds / 60.0).rounded()))
    }
}

struct DailyBaselineSample: Sendable, Codable, Equatable {
    let dayKey: String
    let date: Date
    let totalSleepMinutes: Int
    let remMinutes: Int
    let deepMinutes: Int
    let restingHeartRateBpm: Double?
    let sleepHeartRateAvgBpm: Double?
    let hrvSdnAvgMs: Double?
    let respiratoryRateAvg: Double?
    let wristTemperatureCelsius: Double?
    let activeEnergyKcal: Double?
    let dailyTrainingLoad: Double

    // Campos estendidos da Fase A7 (histórico universal de 7/30/90 dias)
    let steps: Int?
    let workoutMinutes: Int
    let workoutCount: Int
    let workoutActiveCaloriesKcal: Double?
    let bodyBatteryLeft: Int?
    let bodyBatteryCharged: Int?
    let bodyBatteryDrained: Int?
    let fatigueATL: Double?
    let stressAverage: Double?
    let stressLowest: Double?
    let stressHighest: Double?

    init(
        dayKey: String,
        date: Date,
        totalSleepMinutes: Int,
        remMinutes: Int,
        deepMinutes: Int,
        restingHeartRateBpm: Double?,
        sleepHeartRateAvgBpm: Double?,
        hrvSdnAvgMs: Double?,
        respiratoryRateAvg: Double?,
        wristTemperatureCelsius: Double?,
        activeEnergyKcal: Double?,
        dailyTrainingLoad: Double,
        steps: Int? = nil,
        workoutMinutes: Int = 0,
        workoutCount: Int = 0,
        workoutActiveCaloriesKcal: Double? = nil,
        bodyBatteryLeft: Int? = nil,
        bodyBatteryCharged: Int? = nil,
        bodyBatteryDrained: Int? = nil,
        fatigueATL: Double? = nil,
        stressAverage: Double? = nil,
        stressLowest: Double? = nil,
        stressHighest: Double? = nil
    ) {
        self.dayKey = dayKey
        self.date = date
        self.totalSleepMinutes = totalSleepMinutes
        self.remMinutes = remMinutes
        self.deepMinutes = deepMinutes
        self.restingHeartRateBpm = restingHeartRateBpm
        self.sleepHeartRateAvgBpm = sleepHeartRateAvgBpm
        self.hrvSdnAvgMs = hrvSdnAvgMs
        self.respiratoryRateAvg = respiratoryRateAvg
        self.wristTemperatureCelsius = wristTemperatureCelsius
        self.activeEnergyKcal = activeEnergyKcal
        self.dailyTrainingLoad = dailyTrainingLoad
        self.steps = steps
        self.workoutMinutes = workoutMinutes
        self.workoutCount = workoutCount
        self.workoutActiveCaloriesKcal = workoutActiveCaloriesKcal
        self.bodyBatteryLeft = bodyBatteryLeft
        self.bodyBatteryCharged = bodyBatteryCharged
        self.bodyBatteryDrained = bodyBatteryDrained
        self.fatigueATL = fatigueATL
        self.stressAverage = stressAverage
        self.stressLowest = stressLowest
        self.stressHighest = stressHighest
    }

    var hasAnyBiometricData: Bool {
        totalSleepMinutes > 0
            || restingHeartRateBpm != nil
            || sleepHeartRateAvgBpm != nil
            || hrvSdnAvgMs != nil
            || respiratoryRateAvg != nil
            || wristTemperatureCelsius != nil
            || (activeEnergyKcal ?? 0) > 0
            || (steps ?? 0) > 0
            || dailyTrainingLoad > 0
    }
}

struct RawDayMetrics: Sendable, Codable, Equatable {
    let date: Date
    let steps: Int?
    let activeEnergyKcal: Double?
    let basalEnergyKcal: Double?
    let restingHeartRateBpm: Double?
    let heartRateSummary: HeartRateDaySummary
    let heartRateSamples: [TimedMetricSample]
    let sleepHeartRateAvgBpm: Double?
    let hrvSamples: [TimedMetricSample]
    let sleepSummary: RawSleepSummary
    let respiratoryRateSummary: MetricRangeSummary
    let wristTemperatureCelsius: Double?
    let wristTemperatureDate: Date?
    let heartRateRecoveryBpm: Double?
    let heartRateRecoveryDate: Date?
    let workouts: [RawWorkoutSummary]
    let recentWorkouts: [RawWorkoutSummary]
    let metricErrors: [String: String]
    let fetchedAt: Date

    var hrvAverageMs: Double? {
        guard !hrvSamples.isEmpty else { return nil }
        let sum = hrvSamples.reduce(0.0) { $0 + $1.value }
        return sum / Double(hrvSamples.count)
    }

    var hrvLatestMs: Double? {
        hrvSamples.max(by: { $0.date < $1.date })?.value
    }

    static func unavailable(for date: Date, errorMessage: String) -> RawDayMetrics {
        RawDayMetrics(
            date: date,
            steps: nil,
            activeEnergyKcal: nil,
            basalEnergyKcal: nil,
            restingHeartRateBpm: nil,
            heartRateSummary: .empty,
            heartRateSamples: [],
            sleepHeartRateAvgBpm: nil,
            hrvSamples: [],
            sleepSummary: .empty,
            respiratoryRateSummary: .empty,
            wristTemperatureCelsius: nil,
            wristTemperatureDate: nil,
            heartRateRecoveryBpm: nil,
            heartRateRecoveryDate: nil,
            workouts: [],
            recentWorkouts: [],
            metricErrors: ["HealthKit": errorMessage],
            fetchedAt: Date()
        )
    }
}
