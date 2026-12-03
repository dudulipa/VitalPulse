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
            return "Baseline pessoal consolidado com base em \(days) dias válidos nos últimos 30 dias."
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
        recoveryBaselines: RecoveryBaselineStats = .empty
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
    let targetSleepMinutes: Int
    let totalAsleepMinutes: Int
    let statusLabel: String
    let inputsBreakdown: [MetricInputItem]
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
}

struct BatteryPoint: Sendable, Codable, Identifiable, Equatable {
    let id: Int
    let timestamp: Date
    let level: Int
    let delta: Double
}

struct BodyBatteryResult: Sendable, Codable, Equatable {
    let startLevel: Int
    let charged: Int
    let drained: Int
    let left: Int
    let timeline: [BatteryPoint]
    let inputsBreakdown: [MetricInputItem]

    // Telemetria estruturada da Bateria Corporal v2 (Fases 1-3)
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
        calibrationTargetNights: Int = 14,
        isCalibrating: Bool = false,
        allowAwakeMicroRecharge: Bool = false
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
    }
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
    let computedAt: Date
    let cachedHistoryDaysCount: Int
    let fetchedHistoryDaysCount: Int
}
