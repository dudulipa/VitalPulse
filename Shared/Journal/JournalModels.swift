import Foundation

struct UserGoals: Sendable, Codable, Equatable {
    static let sleepMinMinutes: Int = 300   // 5h 00m
    static let sleepMaxMinutes: Int = 660   // 11h 00m
    static let sleepStepMinutes: Int = 15

    static let stepsMin: Int = 1000
    static let stepsMax: Int = 50_000
    static let stepsStep: Int = 500

    static let activeEnergyMinKcal: Int = 100
    static let activeEnergyMaxKcal: Int = 4000
    static let activeEnergyStepKcal: Int = 50

    static let maxHeartRateMinBpm: Int = 120
    static let maxHeartRateMaxBpm: Int = 230
    static let maxHeartRateStepBpm: Int = 1
    static let defaultMaxHeartRateBpm: Int = 190

    var sleepTargetMinutes: Int
    var stepsTarget: Int
    var activeEnergyTargetKcal: Int
    var restingHRAlertThresholdBpm: Int?
    var maxHeartRateBpm: Int

    enum CodingKeys: String, CodingKey {
        case sleepTargetMinutes
        case stepsTarget
        case activeEnergyTargetKcal
        case restingHRAlertThresholdBpm
        case maxHeartRateBpm
    }

    init(
        sleepTargetMinutes: Int,
        stepsTarget: Int,
        activeEnergyTargetKcal: Int,
        restingHRAlertThresholdBpm: Int?,
        maxHeartRateBpm: Int = UserGoals.defaultMaxHeartRateBpm
    ) {
        self.sleepTargetMinutes = sleepTargetMinutes
        self.stepsTarget = stepsTarget
        self.activeEnergyTargetKcal = activeEnergyTargetKcal
        self.restingHRAlertThresholdBpm = restingHRAlertThresholdBpm
        self.maxHeartRateBpm = maxHeartRateBpm
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.sleepTargetMinutes = try container.decode(Int.self, forKey: .sleepTargetMinutes)
        self.stepsTarget = try container.decode(Int.self, forKey: .stepsTarget)
        self.activeEnergyTargetKcal = try container.decode(Int.self, forKey: .activeEnergyTargetKcal)
        self.restingHRAlertThresholdBpm = try container.decodeIfPresent(Int.self, forKey: .restingHRAlertThresholdBpm)
        self.maxHeartRateBpm = try container.decodeIfPresent(Int.self, forKey: .maxHeartRateBpm)
            ?? Self.defaultMaxHeartRateBpm
    }

    static let `default` = UserGoals(
        sleepTargetMinutes: 480,
        stepsTarget: 8000,
        activeEnergyTargetKcal: 500,
        restingHRAlertThresholdBpm: nil,
        maxHeartRateBpm: UserGoals.defaultMaxHeartRateBpm
    )

    var formattedSleepTarget: String {
        RawSleepSummary.formatDuration(minutes: sleepTargetMinutes)
    }

    func clamped() -> UserGoals {
        let clampedSleep = min(Self.sleepMaxMinutes, max(Self.sleepMinMinutes, sleepTargetMinutes))
        let snappedSleep = (clampedSleep / Self.sleepStepMinutes) * Self.sleepStepMinutes
        let clampedSteps = min(Self.stepsMax, max(Self.stepsMin, stepsTarget))
        let clampedKcal = min(Self.activeEnergyMaxKcal, max(Self.activeEnergyMinKcal, activeEnergyTargetKcal))
        let clampedAlert = restingHRAlertThresholdBpm.map { min(120, max(40, $0)) }
        let clampedMaxHR = min(Self.maxHeartRateMaxBpm, max(Self.maxHeartRateMinBpm, maxHeartRateBpm))

        return UserGoals(
            sleepTargetMinutes: snappedSleep,
            stepsTarget: clampedSteps,
            activeEnergyTargetKcal: clampedKcal,
            restingHRAlertThresholdBpm: clampedAlert,
            maxHeartRateBpm: clampedMaxHR
        )
    }
}

enum HabitTagCategory: String, Sendable, Codable, Equatable {
    case positivo
    case neutro
    case atencao
}

struct HabitTagDefinition: Sendable, Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let symbolName: String
    let category: HabitTagCategory

    static let defaultCatalog: [HabitTagDefinition] = [
        HabitTagDefinition(
            id: "caffeine_late",
            title: "Cafeína tarde",
            symbolName: "cup.and.saucer.fill",
            category: .atencao
        ),
        HabitTagDefinition(
            id: "alcohol",
            title: "Álcool",
            symbolName: "wineglass.fill",
            category: .atencao
        ),
        HabitTagDefinition(
            id: "muscle_soreness",
            title: "Dor muscular",
            symbolName: "figure.strengthtraining.traditional",
            category: .atencao
        ),
        HabitTagDefinition(
            id: "hydration_ok",
            title: "Hidratação em dia",
            symbolName: "drop.fill",
            category: .positivo
        ),
        HabitTagDefinition(
            id: "high_mental_stress",
            title: "Estresse mental alto",
            symbolName: "brain.head.profile",
            category: .atencao
        ),
        HabitTagDefinition(
            id: "late_meal",
            title: "Refeição tarde",
            symbolName: "fork.knife",
            category: .atencao
        ),
        HabitTagDefinition(
            id: "stretching_mobility",
            title: "Alongamento / Mobilidade",
            symbolName: "figure.cooldown",
            category: .positivo
        ),
        HabitTagDefinition(
            id: "feeling_sick",
            title: "Mal-estar / Gripe",
            symbolName: "thermometer.medium",
            category: .atencao
        )
    ]
}

struct DailyJournalEntry: Sendable, Codable, Equatable {
    let dayKey: String
    var selectedTagIDs: [String]
    var note: String
    var updatedAt: Date
    var morningFeelingScore: Int?
    var eveningFeelingScore: Int?

    enum CodingKeys: String, CodingKey {
        case dayKey
        case selectedTagIDs
        case note
        case updatedAt
        case morningFeelingScore
        case eveningFeelingScore
    }

    init(
        dayKey: String,
        selectedTagIDs: [String] = [],
        note: String = "",
        updatedAt: Date = Date(),
        morningFeelingScore: Int? = nil,
        eveningFeelingScore: Int? = nil
    ) {
        self.dayKey = dayKey
        self.selectedTagIDs = selectedTagIDs
        self.note = note
        self.updatedAt = updatedAt
        self.morningFeelingScore = Self.clampFeelingScore(morningFeelingScore)
        self.eveningFeelingScore = Self.clampFeelingScore(eveningFeelingScore)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.dayKey = try container.decode(String.self, forKey: .dayKey)
        self.selectedTagIDs = try container.decodeIfPresent([String].self, forKey: .selectedTagIDs) ?? []
        self.note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        self.morningFeelingScore = Self.clampFeelingScore(
            try container.decodeIfPresent(Int.self, forKey: .morningFeelingScore)
        )
        self.eveningFeelingScore = Self.clampFeelingScore(
            try container.decodeIfPresent(Int.self, forKey: .eveningFeelingScore)
        )
    }

    static func clampFeelingScore(_ score: Int?) -> Int? {
        score.map { min(5, max(1, $0)) }
    }

    var isEmpty: Bool {
        selectedTagIDs.isEmpty
            && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && morningFeelingScore == nil
            && eveningFeelingScore == nil
    }
}

struct JournalBackupPayload: Sendable, Codable, Equatable {
    static let currentSchemaVersion: Int = 1
    static let expectedAppName: String = "VitalPulse"

    let schemaVersion: Int
    let exportedAt: Date
    let appName: String
    let goals: UserGoals
    let entries: [String: DailyJournalEntry]

    init(
        schemaVersion: Int = JournalBackupPayload.currentSchemaVersion,
        exportedAt: Date = Date(),
        appName: String = JournalBackupPayload.expectedAppName,
        goals: UserGoals,
        entries: [String: DailyJournalEntry]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.appName = appName
        self.goals = goals
        self.entries = entries
    }
}

enum JournalImportStrategy: String, Sendable, Codable, Equatable {
    case merge
    case replace
}

struct JournalImportReport: Sendable, Equatable {
    let strategy: JournalImportStrategy
    let importedEntriesCount: Int
    let totalEntriesAfterImport: Int
    let goalsUpdated: Bool
}

enum JournalStoreError: Error, LocalizedError, Equatable, Sendable {
    case invalidJSON(String)
    case unsupportedSchemaVersion(Int)
    case invalidAppName(String)

    var errorDescription: String? {
        switch self {
        case .invalidJSON(let detail):
            return "Arquivo JSON inválido ou corrompido: \(detail)"
        case .unsupportedSchemaVersion(let version):
            return "Versão de schema incompatível (\(version)). Este app suporta apenas schemaVersion = \(JournalBackupPayload.currentSchemaVersion)."
        case .invalidAppName(let name):
            return "Backup incompatível (appName '\(name)' diferente de '\(JournalBackupPayload.expectedAppName)')."
        }
    }
}
