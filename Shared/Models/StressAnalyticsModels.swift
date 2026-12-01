import Foundation

// MARK: - Stress Mood & Patterns (Shared Pure Models — Watch-ready)

enum StressMoodLevel: String, CaseIterable, Identifiable, Sendable, Codable {
    case great
    case normal
    case payAttention
    case overload

    var id: String { rawValue }

    var title: String {
        switch self {
        case .great: return "Great"
        case .normal: return "Normal"
        case .payAttention: return "Pay Attention"
        case .overload: return "Overload"
        }
    }

    var shortCaption: String {
        switch self {
        case .great: return "Calmo e recuperado"
        case .normal: return "Equilíbrio autonômico"
        case .payAttention: return "Atenção ao ritmo"
        case .overload: return "Sobrecarga elevada"
        }
    }
}

enum StressPatternRange: String, CaseIterable, Identifiable, Sendable {
    case days7 = "7 Dias"
    case weeks4 = "4 Semanas"

    var id: String { rawValue }

    var dayCount: Int {
        switch self {
        case .days7: return 7
        case .weeks4: return 28
        }
    }
}

enum StressMatrixLevel: String, CaseIterable, Identifiable, Sendable, Codable {
    case low
    case normal
    case high

    var id: String { rawValue }

    var title: String {
        switch self {
        case .low: return "Low"
        case .normal: return "Normal"
        case .high: return "High"
        }
    }
}

enum StressMatrixCellState: Sendable, Equatable {
    case measured(StressMatrixLevel, averageScore: Int)
    case empty
    case future
}

struct StressMatrixCell: Identifiable, Sendable, Equatable {
    let id: String
    /// Bloco de 2 horas: 0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22
    let hourSlot: Int
    let state: StressMatrixCellState

    var hourLabel: String {
        String(format: "%02d", hourSlot)
    }
}

struct StressMatrixRow: Identifiable, Sendable, Equatable {
    let id: String
    let weekdayLabel: String
    let date: Date
    let cells: [StressMatrixCell]
}

struct StressLevelCount: Identifiable, Sendable, Equatable {
    var id: String { level.rawValue }
    let level: StressMatrixLevel
    let periodCount: Int
    /// Percentual normalizado (0...100)
    let percentage: Double
}

struct StressPatternSummary: Sendable, Equatable {
    let range: StressPatternRange
    let dateRangeLabel: String
    let rows: [StressMatrixRow]
    let levelCounts: [StressLevelCount]
    let totalMeasuredPeriods: Int
    let mostStressfulHours: [Int]
    let mostStressfulHoursFormatted: String
    let insightMessage: String
}

// MARK: - Readiness Decomposition (Shared Pure Models — Watch-ready)

enum ReadinessStatus: String, Sendable, Codable, Equatable {
    case ready
    case moderate
    case recover

    var title: String {
        switch self {
        case .ready: return "Ready"
        case .moderate: return "Moderado"
        case .recover: return "Recuperar"
        }
    }

    var headline: String {
        switch self {
        case .ready: return "Boa prontidão para treinos e foco intenso"
        case .moderate: return "Energia moderada — equilibre esforço e pausas"
        case .recover: return "Priorize recuperação, sono e carga leve"
        }
    }
}

struct ReadinessComponentItem: Identifiable, Sendable, Equatable {
    let id: String
    let title: String
    let valueText: String
    let detailText: String
    let pointsDelta: Int
    let status: MetricStatus
    let symbolName: String
}

struct ReadinessBreakdown: Sendable, Equatable {
    let score: Int?
    let status: ReadinessStatus
    let summaryHeadline: String
    let components: [ReadinessComponentItem]
    let batteryCharged: Int
    let batteryDrained: Int
    let batteryLeft: Int
}
