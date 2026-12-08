import Foundation

final class JournalStore: @unchecked Sendable {
    private let fileURL: URL
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    private(set) var goals: UserGoals = .default
    private(set) var entries: [String: DailyJournalEntry] = [:]
    private(set) var lastModifiedAt: Date?

    init(baseURL: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager

        let directoryURL: URL
        if let baseURL {
            directoryURL = baseURL
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            directoryURL = appSupport.appendingPathComponent("VitalPulse", isDirectory: true)
        }
        self.fileURL = directoryURL.appendingPathComponent("journal.json")

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        load()
    }

    func load() {
        guard fileManager.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let payload = try? decoder.decode(JournalBackupPayload.self, from: data),
              payload.schemaVersion == JournalBackupPayload.currentSchemaVersion else {
            return
        }

        self.goals = payload.goals.clamped()
        self.entries = payload.entries
        self.lastModifiedAt = payload.exportedAt
    }

    func save(now: Date = Date()) {
        let dir = fileURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let payload = JournalBackupPayload(
            schemaVersion: JournalBackupPayload.currentSchemaVersion,
            exportedAt: now,
            appName: JournalBackupPayload.expectedAppName,
            goals: goals,
            entries: entries
        )

        guard let data = try? encoder.encode(payload) else { return }
        try? data.write(to: fileURL, options: [.atomic])
        self.lastModifiedAt = now
    }

    func updateGoals(_ newGoals: UserGoals, now: Date = Date()) {
        self.goals = newGoals.clamped()
        save(now: now)
    }

    func entry(for dayKey: String) -> DailyJournalEntry {
        entries[dayKey] ?? DailyJournalEntry(dayKey: dayKey)
    }

    func toggleTag(_ tagID: String, for dayKey: String, now: Date = Date()) {
        var current = entry(for: dayKey)
        if let existingIndex = current.selectedTagIDs.firstIndex(of: tagID) {
            current.selectedTagIDs.remove(at: existingIndex)
        } else {
            current.selectedTagIDs.append(tagID)
        }
        current.updatedAt = now

        if current.isEmpty {
            entries.removeValue(forKey: dayKey)
        } else {
            entries[dayKey] = current
        }
        save(now: now)
    }

    func updateNote(_ note: String, for dayKey: String, now: Date = Date()) {
        var current = entry(for: dayKey)
        current.note = note
        current.updatedAt = now

        if current.isEmpty {
            entries.removeValue(forKey: dayKey)
        } else {
            entries[dayKey] = current
        }
        save(now: now)
    }

    func updateMorningFeeling(_ score: Int?, for dayKey: String, now: Date = Date()) {
        var current = entry(for: dayKey)
        current.morningFeelingScore = DailyJournalEntry.clampFeelingScore(score)
        current.updatedAt = now

        if current.isEmpty {
            entries.removeValue(forKey: dayKey)
        } else {
            entries[dayKey] = current
        }
        save(now: now)
    }

    func updateEveningFeeling(_ score: Int?, for dayKey: String, now: Date = Date()) {
        var current = entry(for: dayKey)
        current.eveningFeelingScore = DailyJournalEntry.clampFeelingScore(score)
        current.updatedAt = now

        if current.isEmpty {
            entries.removeValue(forKey: dayKey)
        } else {
            entries[dayKey] = current
        }
        save(now: now)
    }

    func updateHooperCheckIn(_ hooper: HooperCheckIn?, for dayKey: String, now: Date = Date()) {
        var current = entry(for: dayKey)
        if let hooper, !hooper.isEmpty {
            current.hooperCheckIn = HooperCheckIn(
                fatigue: hooper.fatigue,
                stress: hooper.stress,
                soreness: hooper.soreness,
                sleepQuality: hooper.sleepQuality
            )
        } else {
            current.hooperCheckIn = nil
        }
        current.updatedAt = now

        if current.isEmpty {
            entries.removeValue(forKey: dayKey)
        } else {
            entries[dayKey] = current
        }
        save(now: now)
    }

    /// Fase B2 — merge não destrutivo de um check-in vindo do Apple Watch.
    ///
    /// Aplica Tags + Hooper somente se `clientTimestamp >= updatedAt` do registro existente
    /// (registro ausente = `.distantPast`). `note`, `morningFeelingScore` e `eveningFeelingScore`
    /// digitados no iPhone são SEMPRE preservados. Retorna `true` quando o diário mudou.
    @discardableResult
    func applyWatchCheckIn(_ payload: WatchCheckInPayload, now: Date = Date()) -> Bool {
        guard payload.isValid else { return false }
        let existing = entries[payload.dayKey]
        guard payload.clientTimestamp >= (existing?.updatedAt ?? .distantPast) else { return false }

        var merged = existing ?? DailyJournalEntry(dayKey: payload.dayKey, updatedAt: payload.clientTimestamp)
        merged.selectedTagIDs = payload.selectedTagIDs
        merged.hooperCheckIn = payload.hooperCheckIn.flatMap { hooper in
            hooper.isEmpty ? nil : HooperCheckIn(
                fatigue: hooper.fatigue,
                stress: hooper.stress,
                soreness: hooper.soreness,
                sleepQuality: hooper.sleepQuality
            )
        }
        // Carimbo da ação no relógio: mantém a ordenação determinística entre aparelhos.
        merged.updatedAt = payload.clientTimestamp

        if merged.isEmpty {
            entries.removeValue(forKey: payload.dayKey)
        } else {
            entries[payload.dayKey] = merged
        }
        save(now: now)
        return true
    }

    func exportJSONData(now: Date = Date()) throws -> Data {
        let payload = JournalBackupPayload(
            schemaVersion: JournalBackupPayload.currentSchemaVersion,
            exportedAt: now,
            appName: JournalBackupPayload.expectedAppName,
            goals: goals,
            entries: entries
        )
        return try encoder.encode(payload)
    }

    @discardableResult
    func importJSONData(
        _ data: Data,
        strategy: JournalImportStrategy,
        now: Date = Date()
    ) throws -> JournalImportReport {
        let payload: JournalBackupPayload
        do {
            payload = try decoder.decode(JournalBackupPayload.self, from: data)
        } catch {
            throw JournalStoreError.invalidJSON(error.localizedDescription)
        }

        guard payload.schemaVersion == JournalBackupPayload.currentSchemaVersion else {
            throw JournalStoreError.unsupportedSchemaVersion(payload.schemaVersion)
        }

        guard payload.appName == JournalBackupPayload.expectedAppName else {
            throw JournalStoreError.invalidAppName(payload.appName)
        }

        let sanitizedGoals = payload.goals.clamped()
        var importedCount = 0

        switch strategy {
        case .replace:
            self.goals = sanitizedGoals
            self.entries = payload.entries
            importedCount = payload.entries.count

        case .merge:
            self.goals = sanitizedGoals
            for (key, incoming) in payload.entries {
                if let existing = self.entries[key] {
                    if incoming.updatedAt >= existing.updatedAt {
                        self.entries[key] = incoming
                        importedCount += 1
                    }
                } else {
                    self.entries[key] = incoming
                    importedCount += 1
                }
            }
        }

        save(now: now)

        return JournalImportReport(
            strategy: strategy,
            importedEntriesCount: importedCount,
            totalEntriesAfterImport: entries.count,
            goalsUpdated: true
        )
    }

    /// Cria um JournalStore isolado em diretório temporário para o modo `-useMockData`,
    /// garantindo que demonstrações e prints no simulador nunca sobrescrevam dados reais.
    static func makeMockDemoStore(
        for today: Date = Date(),
        calendar: Calendar = .current
    ) -> JournalStore {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseMockJournal-\(UUID().uuidString)", isDirectory: true)
        let store = JournalStore(baseURL: tempDir)
        let todayStart = calendar.startOfDay(for: today)

        for offset in 1...45 {
            guard let pastDate = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { continue }
            let key = DayKey.string(for: pastDate, calendar: calendar)
            if offset % 2 == 0 || offset % 3 == 0 {
                store.toggleTag("hydration_ok", for: key, now: pastDate)
            }
            if offset % 3 == 1 {
                store.toggleTag("stretching_mobility", for: key, now: pastDate)
            }
            if offset % 5 == 0 {
                store.toggleTag("caffeine_late", for: key, now: pastDate)
            }
            if offset % 6 == 2 {
                store.toggleTag("muscle_soreness", for: key, now: pastDate)
            }
        }

        let todayKey = DayKey.string(for: todayStart, calendar: calendar)
        store.toggleTag("hydration_ok", for: todayKey, now: today)
        store.toggleTag("stretching_mobility", for: todayKey, now: today)
        store.updateMorningFeeling(4, for: todayKey, now: today)
        store.updateEveningFeeling(4, for: todayKey, now: today)
        store.updateHooperCheckIn(
            HooperCheckIn(fatigue: 2, stress: 3, soreness: 2, sleepQuality: 2),
            for: todayKey,
            now: today
        )
        store.updateNote(
            "Treino matinal com boa disposição e hidratação constante ao longo do dia.",
            for: todayKey,
            now: today
        )
        return store
    }
}
