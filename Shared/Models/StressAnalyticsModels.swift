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

    var pixelTitle: String {
        title.uppercased()
    }

    var rangeLabel: String {
        switch self {
        case .great: return "0–25"
        case .normal: return "26–50"
        case .payAttention: return "51–75"
        case .overload: return "76–100"
        }
    }

    var spriteAssetName: String {
        switch self {
        case .great: return "stress_char_great"
        case .normal: return "stress_char_normal"
        case .payAttention: return "stress_char_pay_attention"
        case .overload: return "stress_char_overload"
        }
    }

    /// Cenário de fundo do palco hero da aba Stress (`Assets.xcassets/StressBackgrounds`).
    var backgroundAssetName: String {
        switch self {
        case .great: return "stress_bg_great"
        case .normal: return "stress_bg_normal"
        case .payAttention: return "stress_bg_pay_attention"
        case .overload: return "stress_bg_overload"
        }
    }

    /// Escore representativo da faixa, usado só pelo launch argument `-stressMockZone` (CI/screenshots).
    var mockRepresentativeScore: Int {
        switch self {
        case .great: return 18
        case .normal: return 41
        case .payAttention: return 63
        case .overload: return 86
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

    var guidanceMessage: String {
        switch self {
        case .great:
            return "Sistema nervoso em ótimo equilíbrio — excelente momento para foco ou recuperação."
        case .normal:
            return "Ritmo autonômico estável ao longo do dia — mantenha sua cadência habitual."
        case .payAttention:
            return "Ritmo elevado nas últimas horas — uma pausa breve ajuda a desacelerar."
        case .overload:
            return "Sobrecarga autonômica alta — priorize respiração lenta, hidratação e descanso."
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

    var pixelTitle: String {
        title.uppercased()
    }

    var faceAssetName: String {
        switch self {
        case .low: return "stress_face_low"
        case .normal: return "stress_face_normal"
        case .high: return "stress_face_high"
        }
    }

    var rangeLabel: String {
        switch self {
        case .low: return "0–33"
        case .normal: return "34–66"
        case .high: return "67–100"
        }
    }
}

/// Fonte única de verdade para classificar qualquer escore de estresse (0–100)
/// em ambos os sistemas visuais (4 estados do Bonequinho Hero + 3 faixas das Carinhas).
struct StressZoneClassification: Sendable, Equatable {
    let score: Int
    let mood: StressMoodLevel
    let matrixLevel: StressMatrixLevel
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
