import Foundation

/// Diário e metas num único JSON. Leitura e gravação ficam numa fila própria, fora da main thread.
final class JournalStore: @unchecked Sendable {
    /// Uma fila para todas as instâncias: quem abre o mesmo arquivo lê depois das gravações pendentes.
    private static let ioQueue = DispatchQueue(label: "vitalpulse.journal.io", qos: .userInitiated)

    private enum FileContents: Sendable {
        case missing
        case payload(JournalBackupPayload)
        /// O arquivo existe, mas não abre agora (ex.: iPhone reiniciado e ainda não desbloqueado).
        case unreadable
    }

    private let fileURL: URL
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private var pendingSave: DispatchWorkItem?

    private(set) var goals: UserGoals = .default
    private(set) var entries: [String: DailyJournalEntry] = [:]
    private(set) var lastModifiedAt: Date?
    /// Enquanto o arquivo não foi lido, nada é gravado: gravar por cima apagaria o diário inteiro.
    private(set) var isLoaded = false
    /// Resultado da última leitura/gravação (nil = deu certo), chamado fora da main thread.
    /// Definir antes do primeiro uso; `Shared/` não tem `os.Logger`, então quem usa registra e mostra.
    var onFileStatus: (@Sendable (_ error: String?) -> Void)?

    /// - Parameter deferLoad: só lê o arquivo em `loadInBackground()` (ou na primeira alteração).
    init(baseURL: URL? = nil, fileManager: FileManager = .default, deferLoad: Bool = false) {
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

        if !deferLoad { ensureLoaded() }
    }

    // MARK: - Arquivo

    @MainActor
    func loadInBackground() async {
        guard !isLoaded else { return }
        let contents = await withCheckedContinuation { continuation in
            Self.ioQueue.async { continuation.resume(returning: self.readFile()) }
        }
        // Uma alteração feita nesse meio-tempo já leu o arquivo, e a memória está mais nova que `contents`.
        if !isLoaded { apply(contents) }
    }

    /// `false` = arquivo ilegível agora: a alteração é recusada em vez de sobrescrever o que não foi lido.
    @discardableResult
    private func ensureLoaded() -> Bool {
        if !isLoaded { apply(Self.ioQueue.sync { readFile() }) }
        return isLoaded
    }

    private func apply(_ contents: FileContents) {
        switch contents {
        case .missing:
            isLoaded = true
        case .payload(let payload):
            goals = payload.goals.clamped()
            entries = payload.entries
            lastModifiedAt = payload.exportedAt
            isLoaded = true
        case .unreadable:
            break
        }
    }

    private func readFile() -> FileContents {
        guard fileManager.fileExists(atPath: fileURL.path) else { return .missing }
        do {
            let data = try Data(contentsOf: fileURL)
            if let payload = try? decoder.decode(JournalBackupPayload.self, from: data),
               payload.schemaVersion == JournalBackupPayload.currentSchemaVersion {
                onFileStatus?(nil)
                return .payload(payload)
            }
            // Corrompido ou de uma versão mais nova: guarda o original ao lado, e o diário recomeça vazio.
            let stamp = Int(Date().timeIntervalSince1970)
            try fileManager.moveItem(
                at: fileURL,
                to: fileURL.deletingLastPathComponent().appendingPathComponent("journal-ilegivel-\(stamp).json")
            )
            onFileStatus?("O arquivo do diário estava ilegível. O original foi guardado e o diário recomeçou vazio.")
            return .missing
        } catch {
            onFileStatus?("Não foi possível abrir o diário: \(error.localizedDescription)")
            return .unreadable
        }
    }

    private func save(now: Date) {
        lastModifiedAt = now
        let payload = backupPayload(now: now)
        // Digitação na nota gera uma gravação por letra: as que ainda não começaram dão lugar à mais nova.
        pendingSave?.cancel()
        let work = DispatchWorkItem { [self] in
            do {
                try fileManager.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try encoder.encode(payload).write(to: fileURL, options: [.atomic])
                onFileStatus?(nil)
            } catch {
                onFileStatus?("Não foi possível salvar o diário: \(error.localizedDescription)")
            }
        }
        pendingSave = work
        Self.ioQueue.async(execute: work)
    }

    private func backupPayload(now: Date) -> JournalBackupPayload {
        JournalBackupPayload(exportedAt: now, goals: goals, entries: entries)
    }

    // MARK: - Metas e registros

    func updateGoals(_ newGoals: UserGoals, now: Date = Date()) {
        guard ensureLoaded() else { return }
        goals = newGoals.clamped()
        save(now: now)
    }

    func entry(for dayKey: String) -> DailyJournalEntry {
        entries[dayKey] ?? DailyJournalEntry(dayKey: dayKey)
    }

    private func mutate(_ dayKey: String, now: Date, _ change: (inout DailyJournalEntry) -> Void) {
        guard ensureLoaded() else { return }
        var current = entry(for: dayKey)
        change(&current)
        current.updatedAt = now
        entries[dayKey] = current.isEmpty ? nil : current
        save(now: now)
    }

    func toggleTag(_ tagID: String, for dayKey: String, now: Date = Date()) {
        mutate(dayKey, now: now) { entry in
            if let existingIndex = entry.selectedTagIDs.firstIndex(of: tagID) {
                entry.selectedTagIDs.remove(at: existingIndex)
            } else {
                entry.selectedTagIDs.append(tagID)
            }
        }
    }

    func updateNote(_ note: String, for dayKey: String, now: Date = Date()) {
        mutate(dayKey, now: now) { $0.note = note }
    }

    func updateMorningFeeling(_ score: Int?, for dayKey: String, now: Date = Date()) {
        mutate(dayKey, now: now) { $0.morningFeelingScore = DailyJournalEntry.clampFeelingScore(score) }
    }

    func updateEveningFeeling(_ score: Int?, for dayKey: String, now: Date = Date()) {
        mutate(dayKey, now: now) { $0.eveningFeelingScore = DailyJournalEntry.clampFeelingScore(score) }
    }

    func updateHooperCheckIn(_ hooper: HooperCheckIn?, for dayKey: String, now: Date = Date()) {
        mutate(dayKey, now: now) { $0.hooperCheckIn = Self.sanitized(hooper) }
    }

    /// Os campos de `HooperCheckIn` são `var`: recriar aplica de novo o limite 1–7.
    private static func sanitized(_ hooper: HooperCheckIn?) -> HooperCheckIn? {
        guard let hooper, !hooper.isEmpty else { return nil }
        return HooperCheckIn(
            fatigue: hooper.fatigue,
            stress: hooper.stress,
            soreness: hooper.soreness,
            sleepQuality: hooper.sleepQuality
        )
    }

    /// Fase B2 — merge não destrutivo de um check-in vindo do Apple Watch.
    ///
    /// Aplica Tags + Hooper somente se `clientTimestamp >= updatedAt` do registro existente
    /// (registro ausente = `.distantPast`). `note`, `morningFeelingScore` e `eveningFeelingScore`
    /// digitados no iPhone são SEMPRE preservados. Retorna `true` quando o diário mudou.
    @discardableResult
    func applyWatchCheckIn(_ payload: WatchCheckInPayload, now: Date = Date()) -> Bool {
        guard payload.isValid, ensureLoaded() else { return false }
        let existing = entries[payload.dayKey]
        guard payload.clientTimestamp >= (existing?.updatedAt ?? .distantPast) else { return false }

        var merged = existing ?? DailyJournalEntry(dayKey: payload.dayKey)
        merged.selectedTagIDs = payload.selectedTagIDs
        merged.hooperCheckIn = Self.sanitized(payload.hooperCheckIn)
        // Carimbo da ação no relógio: mantém a ordenação determinística entre aparelhos.
        merged.updatedAt = payload.clientTimestamp
        entries[payload.dayKey] = merged.isEmpty ? nil : merged
        save(now: now)
        return true
    }

    // MARK: - Backup JSON

    func exportJSONData(now: Date = Date()) throws -> Data {
        guard ensureLoaded() else { throw JournalStoreError.fileUnavailable }
        return try encoder.encode(backupPayload(now: now))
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

        guard ensureLoaded() else { throw JournalStoreError.fileUnavailable }

        goals = payload.goals.clamped()
        var importedCount = 0

        switch strategy {
        case .replace:
            entries = payload.entries
            importedCount = payload.entries.count

        case .merge:
            for (key, incoming) in payload.entries
            where incoming.updatedAt >= (entries[key]?.updatedAt ?? .distantPast) {
                entries[key] = incoming
                importedCount += 1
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
