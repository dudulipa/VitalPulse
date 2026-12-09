import Foundation

enum HistoryRange: Int, CaseIterable, Identifiable, Sendable {
    case days7 = 7
    case days30 = 30
    case days90 = 90

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .days7: return "7 dias"
        case .days30: return "30 dias"
        case .days90: return "90 dias"
        }
    }
}

enum HistoryChartStyle: String, Sendable, Equatable {
    case bar
    case line
}

enum HistoryMetricKind: Hashable, Identifiable, Sendable {
    // Cabeçalho Global & Timeline
    case bodyBatteryLeft
    case bodyBatteryCharged
    case bodyBatteryDrained

    // Aba Vitals / Home Health Monitor
    case sleepDuration
    case fatigueATL
    case hrvSdnn
    case sleepHeartRate
    case respiratoryRate
    case wristTemperature
    case oxygenSaturation

    // Aba Journal
    case steps
    case activeEnergy
    case workoutDuration
    case habitTag(id: String, title: String)

    // Aba Stress
    case stressDailyAverage
    case stressDailyPeak
    case stressDailyLowest

    // Aba Activity
    case workoutCount
    case workoutActiveCalories

    var id: String {
        switch self {
        case .bodyBatteryLeft: return "bodyBatteryLeft"
        case .bodyBatteryCharged: return "bodyBatteryCharged"
        case .bodyBatteryDrained: return "bodyBatteryDrained"
        case .sleepDuration: return "sleepDuration"
        case .fatigueATL: return "fatigueATL"
        case .hrvSdnn: return "hrvSdnn"
        case .sleepHeartRate: return "sleepHeartRate"
        case .respiratoryRate: return "respiratoryRate"
        case .wristTemperature: return "wristTemperature"
        case .oxygenSaturation: return "oxygenSaturation"
        case .steps: return "steps"
        case .activeEnergy: return "activeEnergy"
        case .workoutDuration: return "workoutDuration"
        case .habitTag(let id, _): return "habitTag_\(id)"
        case .stressDailyAverage: return "stressDailyAverage"
        case .stressDailyPeak: return "stressDailyPeak"
        case .stressDailyLowest: return "stressDailyLowest"
        case .workoutCount: return "workoutCount"
        case .workoutActiveCalories: return "workoutActiveCalories"
        }
    }

    var title: String {
        switch self {
        case .bodyBatteryLeft: return "Bateria Corporal (Saldo)"
        case .bodyBatteryCharged: return "Bateria — Recarga (Charged)"
        case .bodyBatteryDrained: return "Bateria — Drenagem (Drained)"
        case .sleepDuration: return "Sono"
        case .fatigueATL: return "Fatigue (ATL)"
        case .hrvSdnn: return "VFC (SDNN)"
        case .sleepHeartRate: return "FC no Sono / Repouso"
        case .respiratoryRate: return "Frequência Respiratória"
        case .wristTemperature: return "Temperatura do Pulso"
        case .oxygenSaturation: return "Oxigênio no Sangue (SpO2)"
        case .steps: return "Passos"
        case .activeEnergy: return "Calorias Ativas"
        case .workoutDuration: return "Tempo de Treino"
        case .habitTag(_, let title): return title
        case .stressDailyAverage: return "Stress Diário (Média)"
        case .stressDailyPeak: return "Stress Diário (Máximo)"
        case .stressDailyLowest: return "Stress Diário (Mínimo)"
        case .workoutCount: return "Frequência de Treinos"
        case .workoutActiveCalories: return "Calorias em Treinos"
        }
    }

    var subtitle: String {
        switch self {
        case .bodyBatteryLeft: return "Saldo final estimado (0–100)"
        case .bodyBatteryCharged: return "Pontos recuperados por sono e repouso"
        case .bodyBatteryDrained: return "Pontos drenados por treinos e stress"
        case .sleepDuration: return "Tempo total dormindo (Xh YYm)"
        case .fatigueATL: return "Carga aguda de treino (EMA 7 dias)"
        case .hrvSdnn: return "Variabilidade da frequência cardíaca (SDNN)"
        case .sleepHeartRate: return "Média durante o sono ou FC em repouso"
        case .respiratoryRate: return "Média noturna (respirações por minuto)"
        case .wristTemperature: return "Temperatura noturna medida no pulso"
        case .oxygenSaturation: return "Saturação de oxigênio medida pelo Apple Watch (%)"
        case .steps: return "Passos acumulados por dia"
        case .activeEnergy: return "Energia ativa diária"
        case .workoutDuration: return "Duração somada dos treinos (Xh YYm)"
        case .habitTag: return "Frequência de marcação no Journal"
        case .stressDailyAverage: return "Carga autonômica média diária (0–100)"
        case .stressDailyPeak: return "Pico diário de stress fisiológico (0–100)"
        case .stressDailyLowest: return "Menor nível diário de stress (0–100)"
        case .workoutCount: return "Quantidade de sessões registradas por dia"
        case .workoutActiveCalories: return "Calorias ativas gastas durante treinos"
        }
    }

    var unitLabel: String {
        switch self {
        case .bodyBatteryLeft, .bodyBatteryCharged, .bodyBatteryDrained: return "pts"
        case .sleepDuration, .workoutDuration: return "Xh YYm"
        case .fatigueATL: return "ATL"
        case .hrvSdnn: return "ms"
        case .sleepHeartRate: return "bpm"
        case .respiratoryRate: return "resp/min"
        case .wristTemperature: return "°C"
        case .oxygenSaturation: return "%"
        case .steps: return "passos"
        case .activeEnergy, .workoutActiveCalories: return "kcal"
        case .habitTag: return "dias"
        case .stressDailyAverage, .stressDailyPeak, .stressDailyLowest: return "0–100"
        case .workoutCount: return "treinos"
        }
    }

    var chartStyle: HistoryChartStyle {
        switch self {
        case .bodyBatteryCharged,
             .bodyBatteryDrained,
             .sleepDuration,
             .steps,
             .activeEnergy,
             .workoutDuration,
             .habitTag,
             .workoutCount,
             .workoutActiveCalories:
            return .bar
        case .bodyBatteryLeft,
             .fatigueATL,
             .hrvSdnn,
             .sleepHeartRate,
             .respiratoryRate,
             .wristTemperature,
             .oxygenSaturation,
             .stressDailyAverage,
             .stressDailyPeak,
             .stressDailyLowest:
            return .line
        }
    }

    var systemImage: String {
        switch self {
        case .bodyBatteryLeft: return "bolt.circle.fill"
        case .bodyBatteryCharged: return "arrow.up.right.circle.fill"
        case .bodyBatteryDrained: return "arrow.down.right.circle.fill"
        case .sleepDuration: return "bed.double.fill"
        case .fatigueATL: return "flame.fill"
        case .hrvSdnn: return "waveform.path.ecg"
        case .sleepHeartRate: return "heart.fill"
        case .respiratoryRate: return "wind"
        case .wristTemperature: return "thermometer.medium"
        case .oxygenSaturation: return "lungs.fill"
        case .steps: return "figure.walk"
        case .activeEnergy: return "flame.fill"
        case .workoutDuration: return "clock.fill"
        case .habitTag: return "checkmark.circle.fill"
        case .stressDailyAverage, .stressDailyPeak, .stressDailyLowest: return "waveform.path.ecg"
        case .workoutCount: return "figure.run"
        case .workoutActiveCalories: return "flame.fill"
        }
    }

    var isDurationMinutes: Bool {
        self == .sleepDuration || self == .workoutDuration
    }

    var isBinaryHabit: Bool {
        if case .habitTag = self { return true }
        return false
    }

    static func fromLaunchArgument(_ raw: String) -> HistoryMetricKind? {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "bodyBatteryLeft": return .bodyBatteryLeft
        case "bodyBatteryCharged": return .bodyBatteryCharged
        case "bodyBatteryDrained": return .bodyBatteryDrained
        case "sleepDuration": return .sleepDuration
        case "fatigueATL": return .fatigueATL
        case "hrvSdnn": return .hrvSdnn
        case "sleepHeartRate": return .sleepHeartRate
        case "respiratoryRate": return .respiratoryRate
        case "wristTemperature": return .wristTemperature
        case "oxygenSaturation": return .oxygenSaturation
        case "steps": return .steps
        case "activeEnergy": return .activeEnergy
        case "workoutDuration": return .workoutDuration
        case "stressDailyAverage": return .stressDailyAverage
        case "stressDailyPeak": return .stressDailyPeak
        case "stressDailyLowest": return .stressDailyLowest
        case "workoutCount": return .workoutCount
        case "workoutActiveCalories": return .workoutActiveCalories
        default: return nil
        }
    }
}

struct HistoryDataPoint: Sendable, Codable, Identifiable, Equatable {
    var id: String { dayKey }

    let dayKey: String
    let date: Date
    /// `nil` representa dia sem medição ("Sem dados") — nunca usar zero falso em sinais fisiológicos.
    let value: Double?
    let secondaryValue: Double?
    let formattedValue: String
}

struct HistorySummaryStats: Sendable, Equatable {
    let average: Double?
    let min: Double?
    let max: Double?
    let latest: Double?
    let formattedAverage: String
    let formattedMin: String
    let formattedMax: String
    let formattedLatest: String
    let validDaysCount: Int
    let totalDaysCount: Int
    let trendDeltaText: String?
    let referenceBand: ClosedRange<Double>?
    let goalLineValue: Double?
}

struct MetricHistorySeries: Sendable, Equatable {
    let metric: HistoryMetricKind
    let range: HistoryRange
    let chartStyle: HistoryChartStyle
    let unitLabel: String
    let subtitle: String
    let points: [HistoryDataPoint]
    let stats: HistorySummaryStats
}
