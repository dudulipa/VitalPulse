import Foundation

enum ActivityPeriodFilter: String, CaseIterable, Identifiable, Sendable {
    case days7 = "7 dias"
    case days30 = "30 dias"
    case days90 = "90 dias"
    case all = "Tudo"

    var id: String { rawValue }

    var dayWindow: Int? {
        switch self {
        case .days7: return 7
        case .days30: return 30
        case .days90: return 90
        case .all: return nil
        }
    }

    /// Início da janela: N dias corridos com hoje incluído, a mesma do resumo semanal do Coach
    /// (antes era hoje + N dias anteriores, um dia a mais do que o rótulo "7 dias").
    func windowStart(endingOn referenceDate: Date, calendar: Calendar = .current) -> Date? {
        guard let dayWindow else { return nil }
        let dayStart = calendar.startOfDay(for: referenceDate)
        return calendar.date(byAdding: .day, value: -(dayWindow - 1), to: dayStart)
            ?? dayStart.addingTimeInterval(-Double(dayWindow - 1) * 86_400)
    }
}

struct GeoCoordinate: Sendable, Codable, Equatable {
    let latitude: Double
    let longitude: Double
    let altitudeMeters: Double?
    let timestamp: Date?
}

enum HeartRateZoneLevel: Int, CaseIterable, Identifiable, Sendable, Codable {
    case z1 = 1
    case z2 = 2
    case z3 = 3
    case z4 = 4
    case z5 = 5

    var id: Int { rawValue }

    var shortLabel: String {
        "Z\(rawValue)"
    }

    var title: String {
        switch self {
        case .z1: return "Z1 Recuperação"
        case .z2: return "Z2 Aeróbico Leve"
        case .z3: return "Z3 Tempo"
        case .z4: return "Z4 Limiar"
        case .z5: return "Z5 Máximo"
        }
    }

    var percentRangeLabel: String {
        switch self {
        case .z1: return "50–60%"
        case .z2: return "60–70%"
        case .z3: return "70–80%"
        case .z4: return "80–90%"
        case .z5: return "90–100%+"
        }
    }

    var lowerPercent: Double {
        switch self {
        case .z1: return 0.50
        case .z2: return 0.60
        case .z3: return 0.70
        case .z4: return 0.80
        case .z5: return 0.90
        }
    }

    var upperPercent: Double {
        switch self {
        case .z1: return 0.60
        case .z2: return 0.70
        case .z3: return 0.80
        case .z4: return 0.90
        case .z5: return 1.00
        }
    }
}

struct HeartRateZoneSlice: Sendable, Codable, Identifiable, Equatable {
    var id: Int { zone.rawValue }

    let zone: HeartRateZoneLevel
    let minBpm: Int
    let maxBpm: Int
    let durationSeconds: Double
    /// Percentual normalizado na escala 0...100.
    let percentage: Double

    var bpmRangeLabel: String {
        if zone == .z5 {
            return "\(minBpm)–\(maxBpm)+ bpm"
        }
        return "\(minBpm)–\(maxBpm) bpm"
    }

    var formattedDuration: String {
        let clamped = max(0.0, durationSeconds)
        if clamped > 0 && clamped < 60.0 {
            let secs = Int(clamped.rounded())
            return String(format: "0m %02ds", secs)
        }
        return RawSleepSummary.formatDuration(minutes: Int((clamped / 60.0).rounded()))
    }
}

struct SportBaselineComparison: Sendable, Codable, Equatable {
    let hasBaseline: Bool
    let sampleWorkoutCount: Int
    let minimumRequiredCount: Int
    let avgDurationSeconds: Double?
    let durationDeltaPercent: Double?
    let avgActiveEnergyKcal: Double?
    let energyDeltaPercent: Double?
    let avgHeartRateBpm: Double?
    let heartRateDeltaBpm: Double?
    let avgDistanceMeters: Double?
    let distanceDeltaPercent: Double?

    static func empty(
        sampleWorkoutCount: Int = 0,
        minimumRequiredCount: Int = ActivityEngine.sportBaselineMinimumWorkouts
    ) -> SportBaselineComparison {
        SportBaselineComparison(
            hasBaseline: false,
            sampleWorkoutCount: sampleWorkoutCount,
            minimumRequiredCount: minimumRequiredCount,
            avgDurationSeconds: nil,
            durationDeltaPercent: nil,
            avgActiveEnergyKcal: nil,
            energyDeltaPercent: nil,
            avgHeartRateBpm: nil,
            heartRateDeltaBpm: nil,
            avgDistanceMeters: nil,
            distanceDeltaPercent: nil
        )
    }
}

struct WorkoutDetailData: Sendable, Codable, Equatable {
    let summary: RawWorkoutSummary
    let heartRateSamples: [TimedMetricSample]
    let routeCoordinates: [GeoCoordinate]
    let zones: [HeartRateZoneSlice]
    let sportBaseline: SportBaselineComparison
    let heartRateRecoveryBpm: Double?
    let heartRateRecoverySource: String
    let detailErrors: [String]

    var elevationGainMeters: Double? {
        ActivityEngine.computeElevationGainMeters(from: routeCoordinates)
    }
}

extension RawWorkoutSummary {
    /// SF Symbol representativo da modalidade (baseado no rawValue de HKWorkoutActivityType).
    var sportSymbolName: String {
        switch activityTypeCode {
        case 37: return "figure.run"                         // running
        case 52: return "figure.walk"                        // walking
        case 13: return "figure.outdoor.cycle"               // cycling
        case 50, 20: return "dumbbell.fill"                  // traditional/functional strength
        case 46: return "figure.pool.swim"                   // swimming
        case 63: return "flame.fill"                         // HIIT
        case 57: return "figure.yoga"                        // yoga
        case 24: return "figure.hiking"                      // hiking
        case 16: return "figure.elliptical"                  // elliptical
        case 35: return "figure.rower"                       // rowing
        case 66: return "figure.pilates"                     // pilates
        case 59: return "figure.core.training"               // coreTraining
        case 41: return "figure.soccer"                      // soccer
        case 48: return "figure.tennis"                      // tennis
        case 44: return "figure.stair.stepper"               // stairClimbing
        case 80: return "figure.cooldown"                    // cooldown
        default: return "figure.mixed.cardio"
        }
    }

    var paceSecondsPerKm: Double? {
        guard let dist = distanceMeters, dist >= 100.0, durationSeconds > 0 else {
            return nil
        }
        return durationSeconds / (dist / 1000.0)
    }

    var formattedPaceMinPerKm: String? {
        guard let pace = paceSecondsPerKm, pace.isFinite, pace > 0 else { return nil }
        let totalSeconds = Int(pace.rounded())
        let mins = totalSeconds / 60
        let secs = totalSeconds % 60
        return String(format: "%d:%02d /km", mins, secs)
    }
}
