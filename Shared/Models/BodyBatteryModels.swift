import Foundation

enum BiologicalSexOption: String, Sendable, Codable, Equatable {
    case male
    case female
    case unspecified

    var label: String {
        switch self {
        case .male: return "Masculino"
        case .female: return "Feminino"
        case .unspecified: return "Não informado"
        }
    }
}

struct BiometricProfile: Sendable, Codable, Equatable {
    static let defaultMaxHeartRateBpm: Int = 190
    static let minMaxHeartRateBpm: Int = 120
    static let maxMaxHeartRateBpm: Int = 230

    let biologicalSex: BiologicalSexOption
    let ageYears: Int?
    let maxHeartRateBpm: Int
    let observedWorkoutMaxHR30dBpm: Int?

    static let `default` = BiometricProfile(
        biologicalSex: .unspecified,
        ageYears: nil,
        maxHeartRateBpm: defaultMaxHeartRateBpm,
        observedWorkoutMaxHR30dBpm: nil
    )

    init(
        biologicalSex: BiologicalSexOption = .unspecified,
        ageYears: Int? = nil,
        maxHeartRateBpm: Int = BiometricProfile.defaultMaxHeartRateBpm,
        observedWorkoutMaxHR30dBpm: Int? = nil
    ) {
        self.biologicalSex = biologicalSex
        self.ageYears = ageYears
        self.maxHeartRateBpm = Self.clampMaxHR(maxHeartRateBpm)
        self.observedWorkoutMaxHR30dBpm = observedWorkoutMaxHR30dBpm.map(Self.clampMaxHR)
    }

    enum CodingKeys: String, CodingKey {
        case biologicalSex
        case ageYears
        case maxHeartRateBpm
        case observedWorkoutMaxHR30dBpm
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.biologicalSex = try container.decodeIfPresent(BiologicalSexOption.self, forKey: .biologicalSex) ?? .unspecified
        self.ageYears = try container.decodeIfPresent(Int.self, forKey: .ageYears)
        let rawMax = try container.decodeIfPresent(Int.self, forKey: .maxHeartRateBpm) ?? Self.defaultMaxHeartRateBpm
        self.maxHeartRateBpm = Self.clampMaxHR(rawMax)
        self.observedWorkoutMaxHR30dBpm = try container.decodeIfPresent(Int.self, forKey: .observedWorkoutMaxHR30dBpm).map(Self.clampMaxHR)
    }

    /// Prioridade: maior FC vista em treinos nos últimos 30 dias -> UserGoals.maxHeartRateBpm (se editado)
    /// -> 220 - idade -> fallback 190.
    static func resolveMaxHeartRate(
        observedWorkoutMaxHR30d: Double?,
        userEditedMaxHeartRateBpm: Int?,
        ageYears: Int?
    ) -> Int {
        if let observed = observedWorkoutMaxHR30d,
           observed.isFinite,
           observed >= Double(minMaxHeartRateBpm) {
            return clampMaxHR(Int(observed.rounded()))
        }
        if let edited = userEditedMaxHeartRateBpm {
            return clampMaxHR(edited)
        }
        if let age = ageYears, age > 0, age < 120 {
            return clampMaxHR(220 - age)
        }
        return defaultMaxHeartRateBpm
    }

    func effectiveMaxHeartRate(userGoalsMaxHeartRateBpm: Int? = nil) -> Int {
        if let observed = observedWorkoutMaxHR30dBpm {
            return Self.clampMaxHR(observed)
        }
        if let goalsHR = userGoalsMaxHeartRateBpm,
           goalsHR != UserGoals.defaultMaxHeartRateBpm {
            return Self.clampMaxHR(goalsHR)
        }
        if maxHeartRateBpm != Self.defaultMaxHeartRateBpm {
            return Self.clampMaxHR(maxHeartRateBpm)
        }
        if let age = ageYears, age > 0, age < 120 {
            return Self.clampMaxHR(220 - age)
        }
        return Self.clampMaxHR(maxHeartRateBpm)
    }

    private static func clampMaxHR(_ value: Int) -> Int {
        min(maxMaxHeartRateBpm, max(minMaxHeartRateBpm, value))
    }
}

struct FiveMinuteActivityBlock: Sendable, Codable, Equatable, Identifiable {
    let index: Int
    let startDate: Date
    let endDate: Date
    let avgHeartRateBpm: Double?
    let steps: Int
    let isSleep: Bool
    let isWorkout: Bool

    var id: Int { index }

    init(
        index: Int,
        startDate: Date,
        endDate: Date,
        avgHeartRateBpm: Double?,
        steps: Int,
        isSleep: Bool,
        isWorkout: Bool
    ) {
        self.index = index
        self.startDate = startDate
        self.endDate = endDate
        self.avgHeartRateBpm = avgHeartRateBpm
        self.steps = max(0, steps)
        self.isSleep = isSleep
        self.isWorkout = isWorkout
    }
}

struct NightRecoveryMetrics: Sendable, Codable, Equatable {
    static let fallbackSleepEfficiencyWithoutAwakeRecord: Double = 0.85

    let nightLnSDNN: Double?
    let nightSDNNMedianMs: Double?
    let nightLnRMSSD: Double?
    let nightRMSSDMs: Double?
    let nightLowest30mHRBpm: Double?
    let hoursSlept: Double
    let sleepEfficiency: Double

    static let empty = NightRecoveryMetrics(
        nightLnSDNN: nil,
        nightSDNNMedianMs: nil,
        nightLnRMSSD: nil,
        nightRMSSDMs: nil,
        nightLowest30mHRBpm: nil,
        hoursSlept: 0.0,
        sleepEfficiency: 0.0
    )

    /// Eficiência calculada estritamente sobre estágios do Apple Watch (asleep / (asleep + awake)),
    /// ignorando `inBed` (inflado pelo iPhone). Fallback `0.85` quando há sono mas nenhum registro de vigília.
    static func computeSleepEfficiency(asleepMinutes: Int, awakeMinutes: Int) -> Double {
        guard asleepMinutes > 0 else { return 0.0 }
        guard awakeMinutes > 0 else {
            return fallbackSleepEfficiencyWithoutAwakeRecord
        }
        let total = Double(asleepMinutes + awakeMinutes)
        guard total > 0 else { return fallbackSleepEfficiencyWithoutAwakeRecord }
        return min(1.0, max(0.0, Double(asleepMinutes) / total))
    }

    /// Calcula a mediana de `ln(SDNN)` estritamente das amostras DENTRO da janela de sono.
    /// Nunca fabrica valor quando não houver leitura intra-sono.
    static func computeNightSDNN(
        hrvSamples: [TimedMetricSample],
        sleepStart: Date?,
        sleepEnd: Date?
    ) -> (lnMedian: Double?, medianMs: Double?) {
        guard let sleepStart, let sleepEnd, sleepEnd > sleepStart else {
            return (nil, nil)
        }
        let inSleepValues = hrvSamples
            .filter { $0.date >= sleepStart && $0.date <= sleepEnd }
            .map(\.value)
            .filter { $0.isFinite && $0 > 0 }

        guard !inSleepValues.isEmpty else {
            return (nil, nil)
        }

        let lnValues = inSleepValues.map { log($0) }
        return (median(lnValues), median(inSleepValues))
    }

    /// Calcula a média dos 30 minutos com menor FC durante a janela de sono,
    /// agrupando amostras intra-sono em blocos de 5 minutos com janela deslizante de 30 minutos.
    /// Faz fallback para `fallbackRestingHR` se não houver leituras de FC dentro do sono.
    static func computeLowest30MinHR(
        samples: [TimedMetricSample],
        sleepStart: Date?,
        sleepEnd: Date?,
        fallbackRestingHR: Double?
    ) -> Double? {
        guard let sleepStart, let sleepEnd, sleepEnd > sleepStart else {
            return fallbackRestingHR
        }
        let inSleep = samples
            .filter { $0.date >= sleepStart && $0.date <= sleepEnd && $0.value.isFinite && $0.value >= 25.0 && $0.value <= 220.0 }
            .sorted { $0.date < $1.date }

        guard !inSleep.isEmpty else {
            return fallbackRestingHR
        }

        let bucketDuration: TimeInterval = 300.0 // 5 min
        let totalDuration = sleepEnd.timeIntervalSince(sleepStart)
        let bucketCount = max(1, Int(ceil(totalDuration / bucketDuration)))

        var bucketSums = Array(repeating: 0.0, count: bucketCount)
        var bucketCounts = Array(repeating: 0, count: bucketCount)

        for sample in inSleep {
            let idx = min(bucketCount - 1, max(0, Int(floor(sample.date.timeIntervalSince(sleepStart) / bucketDuration))))
            bucketSums[idx] += sample.value
            bucketCounts[idx] += 1
        }

        let bucketAverages: [Double?] = (0..<bucketCount).map { idx in
            bucketCounts[idx] > 0 ? (bucketSums[idx] / Double(bucketCounts[idx])) : nil
        }

        let windowSize = 6 // 6 * 5 min = 30 min
        if bucketCount >= windowSize {
            var lowestWindowAvg: Double?
            for startIdx in 0...(bucketCount - windowSize) {
                let slice = bucketAverages[startIdx..<(startIdx + windowSize)].compactMap { $0 }
                guard slice.count >= 2 else { continue }
                let avg = slice.reduce(0.0, +) / Double(slice.count)
                if let currentMin = lowestWindowAvg {
                    lowestWindowAvg = min(currentMin, avg)
                } else {
                    lowestWindowAvg = avg
                }
            }
            if let lowestWindowAvg {
                return lowestWindowAvg
            }
        }

        // Fallback quando a janela de sono é curta ou esparsa: média das amostras intra-sono válidas
        let populated = bucketAverages.compactMap { $0 }
        guard !populated.isEmpty else { return fallbackRestingHR }
        return populated.reduce(0.0, +) / Double(populated.count)
    }

    static func median(_ values: [Double]) -> Double? {
        let valid = values.filter(\.isFinite).sorted()
        guard !valid.isEmpty else { return nil }
        let count = valid.count
        if count % 2 == 1 {
            return valid[count / 2]
        }
        return (valid[count / 2 - 1] + valid[count / 2]) / 2.0
    }
}

/// Baselines de 7 e 60 dias estritamente isolados por fonte de VFC (ln(SDNN) vs ln(RMSSD)) e RHR noturna.
struct RecoveryBaselineStats: Sendable, Codable, Equatable {
    // Baselines isolados de ln(SDNN)
    let sdnn60Mean: Double?
    let sdnn60StdDev: Double?
    let sdnn7Mean: Double?
    let sdnnValidDays: Int

    // Baselines isolados de ln(RMSSD) — NUNCA misturados com SDNN
    let rmssd60Mean: Double?
    let rmssd60StdDev: Double?
    let rmssd7Mean: Double?
    let rmssdValidDays: Int

    // Baseline de 60 dias de RHR noturna (menor média de 30 min no sono)
    let rhr60Mean: Double?
    let rhr60StdDev: Double?
    let rhrValidDays: Int

    static let empty = RecoveryBaselineStats(
        sdnn60Mean: nil,
        sdnn60StdDev: nil,
        sdnn7Mean: nil,
        sdnnValidDays: 0,
        rmssd60Mean: nil,
        rmssd60StdDev: nil,
        rmssd7Mean: nil,
        rmssdValidDays: 0,
        rhr60Mean: nil,
        rhr60StdDev: nil,
        rhrValidDays: 0
    )
}
