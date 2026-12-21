import Foundation

struct MetricInputItem: Sendable, Codable, Identifiable, Equatable {
    let id: String
    let label: String
    let value: String

    init(id: String? = nil, label: String, value: String) {
        self.id = id ?? label
        self.label = label
        self.value = value
    }
}

enum CalibrationStatus: Sendable, Codable, Equatable {
    case calibrating(daysCollected: Int, targetDays: Int)
    case provisional(daysCollected: Int, targetDays: Int)
    case calibrated(daysCollected: Int)

    var badgeText: String {
        switch self {
        case .calibrating(let days, let target):
            return "Calibrando \(days)/\(target)d"
        case .provisional(let days, let target):
            return "Provisório \(days)/\(target)d"
        case .calibrated(let days):
            return "Calibrado (\(days)d)"
        }
    }

    var descriptionText: String {
        switch self {
        case .calibrating(let days, let target):
            return "Coletando histórico inicial (\(days) de \(target) dias). Usando faixas populacionais conservadoras como referência."
        case .provisional(let days, let target):
            return "Baseline pessoal inicial ativo (\(days) de \(target) dias) e em ajuste contínuo."
        case .calibrated(let days):
            return "Baseline pessoal consolidado com base em \(days) dias válidos nos últimos 60 dias."
        }
    }

    var isCalibrating: Bool {
        if case .calibrating = self { return true }
        return false
    }
}

enum MetricStatus: String, Sendable, Codable, Equatable {
    case optimal
    case normal
    case low
    case high
    case insufficientData

    var label: String {
        switch self {
        case .optimal: return "Ótimo"
        case .normal: return "Normal"
        case .low: return "Baixo"
        case .high: return "Alto"
        case .insufficientData: return "Sem dados"
        }
    }
}

struct MetricBaseline: Sendable, Codable, Equatable, Identifiable {
    let id: String
    let metricName: String
    let unit: String
    let mean: Double?
    let median: Double?
    let standardDeviation: Double?
    let lowerBound: Double?
    let upperBound: Double?
    let sampleDays: Int
    let usedPopulationFallback: Bool
    let todayValue: Double?
    let status: MetricStatus
}

/// Posição de uma leitura na barrinha da faixa pessoal, igual no iPhone e no Watch: a faixa ocupa `zone`.
enum PersonalRangeBar {
    static let zone = 0.3...0.7

    static func position(of value: Double?, low: Double, high: Double) -> Double? {
        guard let value, value.isFinite, high > low else { return nil }
        let raw = zone.lowerBound + (zone.upperBound - zone.lowerBound) * (value - low) / (high - low)
        return min(max(raw, 0.06), 0.94)
    }
}

struct BaselineReport: Sendable, Codable, Equatable {
    let calibrationStatus: CalibrationStatus
    let validHistoryDays: Int
    let sleepMinutes: MetricBaseline
    let hrvSdnnMs: MetricBaseline
    let restingHeartRateBpm: MetricBaseline
    let sleepHeartRateBpm: MetricBaseline
    let respiratoryRate: MetricBaseline
    let wristTemperatureCelsius: MetricBaseline
    let dailyTrainingLoad: MetricBaseline
    let recoveryBaselines: RecoveryBaselineStats
    let oxygenSaturationPercent: MetricBaseline?

    init(
        calibrationStatus: CalibrationStatus,
        validHistoryDays: Int,
        sleepMinutes: MetricBaseline,
        hrvSdnnMs: MetricBaseline,
        restingHeartRateBpm: MetricBaseline,
        sleepHeartRateBpm: MetricBaseline,
        respiratoryRate: MetricBaseline,
        wristTemperatureCelsius: MetricBaseline,
        dailyTrainingLoad: MetricBaseline,
        recoveryBaselines: RecoveryBaselineStats = .empty,
        oxygenSaturationPercent: MetricBaseline? = nil
    ) {
        self.calibrationStatus = calibrationStatus
        self.validHistoryDays = validHistoryDays
        self.sleepMinutes = sleepMinutes
        self.hrvSdnnMs = hrvSdnnMs
        self.restingHeartRateBpm = restingHeartRateBpm
        self.sleepHeartRateBpm = sleepHeartRateBpm
        self.respiratoryRate = respiratoryRate
        self.wristTemperatureCelsius = wristTemperatureCelsius
        self.dailyTrainingLoad = dailyTrainingLoad
        self.recoveryBaselines = recoveryBaselines
        self.oxygenSaturationPercent = oxygenSaturationPercent
    }

    var vitalBaselines: [MetricBaseline] {
        [
            sleepMinutes,
            hrvSdnnMs,
            restingHeartRateBpm,
            sleepHeartRateBpm,
            respiratoryRate,
            wristTemperatureCelsius
        ]
    }
}

struct SleepScoreResult: Sendable, Codable, Equatable {
    let score: Int?
    let durationScore: Int?
    let architectureScore: Int?
    let efficiencyScore: Int?
    let recoveryScore: Int?
    let regularityScore: Int?
    let targetSleepMinutes: Int
    let totalAsleepMinutes: Int
    let statusLabel: String
    let inputsBreakdown: [MetricInputItem]
    let minSleepHRTime: Date?
    let minSleepHRBpm: Double?
    let hoursAfterMinHR: Double?
    let bedtimeDeviationMinutes: Double?
    let medianBedtimeOffsetMinutes: Double?

    init(
        score: Int?,
        durationScore: Int?,
        architectureScore: Int?,
        efficiencyScore: Int?,
        recoveryScore: Int?,
        targetSleepMinutes: Int,
        totalAsleepMinutes: Int,
        statusLabel: String,
        inputsBreakdown: [MetricInputItem],
        regularityScore: Int? = nil,
        minSleepHRTime: Date? = nil,
        minSleepHRBpm: Double? = nil,
        hoursAfterMinHR: Double? = nil,
        bedtimeDeviationMinutes: Double? = nil,
        medianBedtimeOffsetMinutes: Double? = nil
    ) {
        self.score = score
        self.durationScore = durationScore
        self.architectureScore = architectureScore
        self.efficiencyScore = efficiencyScore
        self.recoveryScore = recoveryScore
        self.regularityScore = regularityScore
        self.targetSleepMinutes = targetSleepMinutes
        self.totalAsleepMinutes = totalAsleepMinutes
        self.statusLabel = statusLabel
        self.inputsBreakdown = inputsBreakdown
        self.minSleepHRTime = minSleepHRTime
        self.minSleepHRBpm = minSleepHRBpm
        self.hoursAfterMinHR = hoursAfterMinHR
        self.bedtimeDeviationMinutes = bedtimeDeviationMinutes
        self.medianBedtimeOffsetMinutes = medianBedtimeOffsetMinutes
    }
}

enum FatigueLevel: String, Sendable, Codable, Equatable {
    case light
    case moderate
    case high
    case overload

    var label: String {
        switch self {
        case .light: return "Leve"
        case .moderate: return "Moderada"
        case .high: return "Alta"
        case .overload: return "Sobrecarga"
        }
    }
}

struct FatigueResult: Sendable, Codable, Equatable {
    let dailyLoad: Double
    let atl7d: Double
    let ctl28d: Double
    let acwr: Double?
    let level: FatigueLevel
    let inputsBreakdown: [MetricInputItem]
    let totalTRIMP: Double
    let neuromuscularLoad: Double

    init(
        dailyLoad: Double,
        atl7d: Double,
        ctl28d: Double,
        acwr: Double?,
        level: FatigueLevel,
        inputsBreakdown: [MetricInputItem],
        totalTRIMP: Double = 0.0,
        neuromuscularLoad: Double = 0.0
    ) {
        self.dailyLoad = dailyLoad
        self.atl7d = atl7d
        self.ctl28d = ctl28d
        self.acwr = acwr
        self.level = level
        self.inputsBreakdown = inputsBreakdown
        self.totalTRIMP = totalTRIMP
        self.neuromuscularLoad = neuromuscularLoad
    }
}

enum StressBlockState: String, Sendable, Codable, Equatable {
    case measured
    case interpolated
    case workout
    case noData

    var label: String {
        switch self {
        case .measured: return "Medido"
        case .interpolated: return "Interpolado"
        case .workout: return "Treino"
        case .noData: return "Sem dados"
        }
    }
}

struct FiveMinuteStressBlock: Sendable, Codable, Identifiable, Equatable {
    let id: Int
    let startDate: Date
    let endDate: Date
    let value: Double?
    let state: StressBlockState
    let isSleep: Bool
    let avgHeartRateBpm: Double?
    let steps: Int
    let expectedMetabolicHRBpm: Double?
    let epocBufferBpm: Double
    let additionalHeartRateBpm: Double?
    let hrvModulationDelta: Double?
}

struct StressBlock: Sendable, Codable, Identifiable, Equatable {
    let id: Int
    let startDate: Date
    let endDate: Date
    let value: Int?
    let state: StressBlockState
    let avgHeartRateBpm: Double?
    let hrvModulationDelta: Double?
}

struct StressDayResult: Sendable, Codable, Equatable {
    let blocks: [StressBlock]
    let lowest: Int?
    let current: Int?
    let highest: Int?
    let average: Int?
    let measuredBlockCount: Int
    let interpolatedBlockCount: Int
    let workoutBlockCount: Int
    let noDataBlockCount: Int
    let hrvSamplesUsedCount: Int
    let inputsBreakdown: [MetricInputItem]
    let fiveMinuteBlocks: [FiveMinuteStressBlock]
    let nightStressAverage: Double?
    let epocActiveBlocksCount: Int

    init(
        blocks: [StressBlock],
        lowest: Int?,
        current: Int?,
        highest: Int?,
        average: Int?,
        measuredBlockCount: Int,
        interpolatedBlockCount: Int,
        workoutBlockCount: Int,
        noDataBlockCount: Int,
        hrvSamplesUsedCount: Int,
        inputsBreakdown: [MetricInputItem],
        fiveMinuteBlocks: [FiveMinuteStressBlock] = [],
        nightStressAverage: Double? = nil,
        epocActiveBlocksCount: Int = 0
    ) {
        self.blocks = blocks
        self.lowest = lowest
        self.current = current
        self.highest = highest
        self.average = average
        self.measuredBlockCount = measuredBlockCount
        self.interpolatedBlockCount = interpolatedBlockCount
        self.workoutBlockCount = workoutBlockCount
        self.noDataBlockCount = noDataBlockCount
        self.hrvSamplesUsedCount = hrvSamplesUsedCount
        self.inputsBreakdown = inputsBreakdown
        self.fiveMinuteBlocks = fiveMinuteBlocks
        self.nightStressAverage = nightStressAverage
        self.epocActiveBlocksCount = epocActiveBlocksCount
    }
}

enum SignalConfidenceLevel: Sendable, Codable, Equatable {
    case high
    case medium
    case low
    case calibrating(days: Int, target: Int)

    var badgeText: String {
        switch self {
        case .high: return "Confiança Alta"
        case .medium: return "Confiança Média"
        case .low: return "Confiança Baixa"
        case .calibrating(let days, let target): return "Calibrando \(days)/\(target)d"
        }
    }

    var shortLabel: String {
        switch self {
        case .high: return "Alta"
        case .medium: return "Média"
        case .low: return "Baixa"
        case .calibrating(let days, let target): return "Calibrando \(days)/\(target)d"
        }
    }
}

struct BatteryContributor: Sendable, Codable, Identifiable, Equatable {
    let id: String
    let label: String
    let symbolName: String
    let pointsDelta: Int
    let detailText: String?

    var formattedDelta: String {
        pointsDelta >= 0 ? "+\(pointsDelta)" : "\(pointsDelta)"
    }
}

enum PhysiologicalRadarStatus: Sendable, Codable, Equatable {
    case stable
    case elevatedLoad(markers: [String], consecutiveNights: Int)

    var isElevated: Bool {
        if case .elevatedLoad = self { return true }
        return false
    }
}

struct PhysiologicalRadarResult: Sendable, Codable, Equatable {
    let status: PhysiologicalRadarStatus
    let todayDeviatingMarkers: [String]
    let consecutiveElevatedNights: Int
    let headline: String?
    let message: String?

    static let stable = PhysiologicalRadarResult(
        status: .stable,
        todayDeviatingMarkers: [],
        consecutiveElevatedNights: 0,
        headline: nil,
        message: nil
    )
}

struct BatteryPoint: Sendable, Codable, Identifiable, Equatable {
    let id: Int
    let timestamp: Date
    let level: Int
    let delta: Double
    let isCharging: Bool
    let isNapCharging: Bool
    let isGap: Bool

    enum CodingKeys: String, CodingKey {
        case id, timestamp, level, delta, isCharging, isNapCharging, isGap
    }

    init(
        id: Int,
        timestamp: Date,
        level: Int,
        delta: Double,
        isCharging: Bool = false,
        isNapCharging: Bool = false,
        isGap: Bool = false
    ) {
        self.id = id
        self.timestamp = timestamp
        self.level = level
        self.delta = delta
        self.isCharging = isCharging
        self.isNapCharging = isNapCharging
        self.isGap = isGap
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(Int.self, forKey: .id)
        self.timestamp = try c.decode(Date.self, forKey: .timestamp)
        self.level = try c.decode(Int.self, forKey: .level)
        self.delta = try c.decode(Double.self, forKey: .delta)
        self.isCharging = try c.decodeIfPresent(Bool.self, forKey: .isCharging) ?? (self.delta > 0)
        self.isNapCharging = try c.decodeIfPresent(Bool.self, forKey: .isNapCharging) ?? false
        self.isGap = try c.decodeIfPresent(Bool.self, forKey: .isGap) ?? false
    }
}

struct BodyBatteryResult: Sendable, Codable, Equatable {
    /// Saldo de ontem ao dormir. `startLevel + charged − drained == left`, sempre.
    let startLevel: Int
    let charged: Int
    let drained: Int
    let left: Int
    let timeline: [BatteryPoint]
    let inputsBreakdown: [MetricInputItem]

    // Telemetria estruturada da Bateria Corporal v2/v3 (Stock-and-Flow 5m + Saída Explicável)
    let recoveryFactorQ: Double?
    let zHRV: Double?
    let zRHR: Double?
    let hrvSourceUsed: String?
    let chargeRatePerHour: Double?
    let dailyTRIMP: Double
    let stressMinutes: Int
    let calibrationValidNights: Int
    let calibrationTargetNights: Int
    let isCalibrating: Bool
    let allowAwakeMicroRecharge: Bool

    /// Sono + cochilo + repouso == `charged`.
    let sleepGain: Int
    let napGain: Int
    let restGain: Int
    /// Treino + movimento + stress + basal == `drained`.
    let workoutDrain: Int
    let movementDrain: Int
    let stressDrain: Int
    let basalDrain: Int
    let autonomicMultiplierMANS: Double
    let probableParasympatheticSaturation: Bool
    let confidenceLevel: SignalConfidenceLevel
    let confidenceReason: String?
    let topContributors: [BatteryContributor]
    let divergenceHighlight: String?
    let naps: [NapSession]
    let workoutDrainsByID: [UUID: Int]

    init(
        startLevel: Int,
        charged: Int,
        drained: Int,
        left: Int,
        timeline: [BatteryPoint],
        inputsBreakdown: [MetricInputItem],
        recoveryFactorQ: Double? = nil,
        zHRV: Double? = nil,
        zRHR: Double? = nil,
        hrvSourceUsed: String? = nil,
        chargeRatePerHour: Double? = nil,
        dailyTRIMP: Double = 0.0,
        stressMinutes: Int = 0,
        calibrationValidNights: Int = 0,
        calibrationTargetNights: Int = BodyBatteryEngine.calibrationRequiredNights,
        isCalibrating: Bool = false,
        allowAwakeMicroRecharge: Bool = false,
        sleepGain: Int = 0,
        napGain: Int = 0,
        restGain: Int = 0,
        workoutDrain: Int = 0,
        movementDrain: Int = 0,
        stressDrain: Int = 0,
        basalDrain: Int = 0,
        autonomicMultiplierMANS: Double = 1.0,
        probableParasympatheticSaturation: Bool = false,
        confidenceLevel: SignalConfidenceLevel = .high,
        confidenceReason: String? = nil,
        topContributors: [BatteryContributor] = [],
        divergenceHighlight: String? = nil,
        naps: [NapSession] = [],
        workoutDrainsByID: [UUID: Int] = [:]
    ) {
        self.startLevel = startLevel
        self.charged = charged
        self.drained = drained
        self.left = left
        self.timeline = timeline
        self.inputsBreakdown = inputsBreakdown
        self.recoveryFactorQ = recoveryFactorQ
        self.zHRV = zHRV
        self.zRHR = zRHR
        self.hrvSourceUsed = hrvSourceUsed
        self.chargeRatePerHour = chargeRatePerHour
        self.dailyTRIMP = dailyTRIMP
        self.stressMinutes = stressMinutes
        self.calibrationValidNights = calibrationValidNights
        self.calibrationTargetNights = calibrationTargetNights
        self.isCalibrating = isCalibrating
        self.allowAwakeMicroRecharge = allowAwakeMicroRecharge
        self.sleepGain = sleepGain
        self.napGain = napGain
        self.restGain = restGain
        self.workoutDrain = workoutDrain
        self.movementDrain = movementDrain
        self.stressDrain = stressDrain
        self.basalDrain = basalDrain
        self.autonomicMultiplierMANS = autonomicMultiplierMANS
        self.probableParasympatheticSaturation = probableParasympatheticSaturation
        self.confidenceLevel = confidenceLevel
        self.confidenceReason = confidenceReason
        self.topContributors = topContributors
        self.divergenceHighlight = divergenceHighlight
        self.naps = naps
        self.workoutDrainsByID = workoutDrainsByID
    }

    /// "45 + 57 − 54 = 48%".
    var balanceEquation: String { "\(startLevel) + \(charged) − \(drained) = \(left)%" }
}

struct ComputedDaySummary: Sendable, Codable, Equatable {
    let dayKey: String
    let date: Date
    let isMock: Bool
    let baselines: BaselineReport
    let sleepScore: SleepScoreResult
    let fatigue: FatigueResult
    let stress: StressDayResult
    let bodyBattery: BodyBatteryResult
    let physiologicalRadar: PhysiologicalRadarResult
    let timelineEvents: [DailyTimelineEvent]
    let dailyStrainPercent: Int
    let computedAt: Date
    let cachedHistoryDaysCount: Int
    let fetchedHistoryDaysCount: Int

    init(
        dayKey: String,
        date: Date,
        isMock: Bool,
        baselines: BaselineReport,
        sleepScore: SleepScoreResult,
        fatigue: FatigueResult,
        stress: StressDayResult,
        bodyBattery: BodyBatteryResult,
        physiologicalRadar: PhysiologicalRadarResult = .stable,
        timelineEvents: [DailyTimelineEvent] = [],
        dailyStrainPercent: Int = 0,
        computedAt: Date,
        cachedHistoryDaysCount: Int,
        fetchedHistoryDaysCount: Int
    ) {
        self.dayKey = dayKey
        self.date = date
        self.isMock = isMock
        self.baselines = baselines
        self.sleepScore = sleepScore
        self.fatigue = fatigue
        self.stress = stress
        self.bodyBattery = bodyBattery
        self.physiologicalRadar = physiologicalRadar
        self.timelineEvents = timelineEvents
        self.dailyStrainPercent = min(100, max(0, dailyStrainPercent))
        self.computedAt = computedAt
        self.cachedHistoryDaysCount = cachedHistoryDaysCount
        self.fetchedHistoryDaysCount = fetchedHistoryDaysCount
    }

    /// Houve sono ou FC no dia. Sem isso a Bateria é só o nível padrão descendo, e não serve de "saldo de ontem".
    var hasBatterySignal: Bool {
        sleepScore.totalAsleepMinutes > 0 || stress.measuredBlockCount > 0 || stress.workoutBlockCount > 0
    }
}
