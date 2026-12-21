import Foundation

/// Dias passados já calculados, um JSON por dia. Tudo passa por uma fila própria: gravar não segura quem chama,
/// e quem lê depois enxerga as gravações (e a limpeza) pedidas antes.
final class DailySummaryCache: @unchecked Sendable {
    private static let ioQueue = DispatchQueue(label: "vitalpulse.cache.io", qos: .userInitiated)

    /// Suba este número sempre que uma fórmula dos motores mudar (Bateria, Stress, Sono, Fadiga,
    /// baselines): os dias passados guardados foram calculados com a conta antiga e precisam ser refeitos.
    /// v6: auditorias de 15–16/12 (confiança da Bateria, calibração, fontes do HealthKit) e a revisão geral
    /// (FC máxima, zero do Stress, histórico, temperatura/respiração no dia certo).
    /// v7: revisão do Stress (escala única, EPOC de 2 h, passos dos 10 min anteriores, VFC até ±10 pontos,
    /// FC máx 190 escolhida no Perfil passa a valer).
    /// v8: revisão total de 21/12 (Bateria fecha ponto a ponto, 1º dia parte de 55–85, FC máx de Tanaka,
    /// leituras impossíveis fora da conta, meia hora com treino no Stress, eficiência do sono).
    static let currentSchemaVersion: Int = 8
    /// O Watch pode sincronizar o fim do dia com atraso (madrugada/manhã seguinte): um resumo salvo
    /// antes de `lateSyncGrace` após o fim do dia é provisório e expira após `provisionalMaxAge`.
    static let lateSyncGrace: TimeInterval = 12 * 3600
    static let provisionalMaxAge: TimeInterval = 30 * 60

    private struct CacheEnvelope<T: Codable>: Codable {
        let cacheSchemaVersion: Int
        let savedAt: Date
        let payload: T
    }

    private let baseDirectory: URL
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    /// Falha ao gravar, chamada fora da main thread. Definir antes do primeiro uso (`Shared/` não tem `os.Logger`).
    var onFileError: (@Sendable (String) -> Void)?

    init(baseDirectory: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        if let baseDirectory {
            self.baseDirectory = baseDirectory.appendingPathComponent("VitalPulseCache", isDirectory: true)
        } else {
            let cachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            self.baseDirectory = cachesURL.appendingPathComponent("VitalPulseCache", isDirectory: true)
        }

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        Self.ioQueue.async { [self] in removeOutdatedSchemaDirectories() }
    }

    /// Apaga as pastas de outras versões: nunca mais são lidas e só ocupam espaço.
    private func removeOutdatedSchemaDirectories() {
        guard let entries = try? fileManager.contentsOfDirectory(atPath: baseDirectory.path) else { return }
        for name in entries where name.hasPrefix("v") {
            guard let version = Int(name.dropFirst()), version != Self.currentSchemaVersion else { continue }
            try? fileManager.removeItem(at: baseDirectory.appendingPathComponent(name, isDirectory: true))
        }
    }

    func isClosedPastDay(
        _ date: Date,
        referenceNow: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        calendar.startOfDay(for: date) < calendar.startOfDay(for: referenceNow)
    }

    private func modeDirectory(isMock: Bool) -> URL {
        baseDirectory
            .appendingPathComponent("v\(Self.currentSchemaVersion)", isDirectory: true)
            .appendingPathComponent(isMock ? "mock" : "real", isDirectory: true)
    }


    private func summaryURL(dayKey: String, isMock: Bool) -> URL {
        modeDirectory(isMock: isMock).appendingPathComponent("summary_\(dayKey).json")
    }

    private func baselineURL(dayKey: String, isMock: Bool) -> URL {
        modeDirectory(isMock: isMock).appendingPathComponent("baseline_\(dayKey).json")
    }

    private func write<T: Codable & Sendable>(_ items: [(url: URL, payload: T)], savedAt: Date) {
        guard !items.isEmpty else { return }
        Self.ioQueue.async { [self] in
            do {
                for item in items {
                    try fileManager.createDirectory(
                        at: item.url.deletingLastPathComponent(),
                        withIntermediateDirectories: true
                    )
                    let envelope = CacheEnvelope(
                        cacheSchemaVersion: Self.currentSchemaVersion,
                        savedAt: savedAt,
                        payload: item.payload
                    )
                    try encoder.encode(envelope).write(to: item.url, options: [.atomic])
                }
            } catch {
                onFileError?("Não foi possível gravar o cache dos dias: \(error.localizedDescription)")
            }
        }
    }

    /// Só dentro de `ioQueue`. `try?` de propósito: arquivo ausente, cortado ou de outro formato significa
    /// "não está no cache", e o dia é recalculado a partir do Apple Saúde.
    private func read<T: Codable>(_ url: URL) -> CacheEnvelope<T>? {
        guard let data = try? Data(contentsOf: url),
              let envelope = try? decoder.decode(CacheEnvelope<T>.self, from: data),
              envelope.cacheSchemaVersion == Self.currentSchemaVersion else {
            return nil
        }
        return envelope
    }

    // MARK: - Computed Day Summary

    func saveComputedSummary(
        _ summary: ComputedDaySummary,
        referenceNow: Date = Date(),
        calendar: Calendar = .current
    ) {
        guard isClosedPastDay(summary.date, referenceNow: referenceNow, calendar: calendar) else {
            return
        }
        let url = summaryURL(dayKey: summary.dayKey, isMock: summary.isMock)
        write([(url: url, payload: summary)], savedAt: referenceNow)
    }

    func loadComputedSummary(
        for date: Date,
        isMock: Bool,
        referenceNow: Date = Date(),
        calendar: Calendar = .current
    ) -> ComputedDaySummary? {
        guard isClosedPastDay(date, referenceNow: referenceNow, calendar: calendar) else {
            return nil
        }
        let url = summaryURL(dayKey: DayKey.string(for: date, calendar: calendar), isMock: isMock)
        let stored: CacheEnvelope<ComputedDaySummary>? = Self.ioQueue.sync { read(url) }
        guard let envelope = stored, envelope.payload.isMock == isMock else { return nil }
        let dayEnd = calendar.addingDays(1, to: calendar.startOfDay(for: date))
        if envelope.savedAt < dayEnd.addingTimeInterval(Self.lateSyncGrace),
           referenceNow.timeIntervalSince(envelope.savedAt) > Self.provisionalMaxAge {
            return nil
        }
        return envelope.payload
    }

    func loadComputedSummaries(
        for dayKeys: [String],
        isMock: Bool
    ) -> [String: ComputedDaySummary] {
        Self.ioQueue.sync {
            var result: [String: ComputedDaySummary] = [:]
            for key in dayKeys {
                let stored: CacheEnvelope<ComputedDaySummary>? = read(summaryURL(dayKey: key, isMock: isMock))
                if let summary = stored?.payload, summary.isMock == isMock {
                    result[key] = summary
                }
            }
            return result
        }
    }

    // MARK: - Daily Baseline Samples

    func saveBaselineSamples(
        _ samples: [DailyBaselineSample],
        isMock: Bool,
        referenceNow: Date = Date(),
        calendar: Calendar = .current
    ) {
        let closed = samples.filter { isClosedPastDay($0.date, referenceNow: referenceNow, calendar: calendar) }
        let items = closed.map { (url: baselineURL(dayKey: $0.dayKey, isMock: isMock), payload: $0) }
        write(items, savedAt: referenceNow)
    }

    func loadBaselineSamples(
        for dayKeys: [String],
        isMock: Bool
    ) -> [String: DailyBaselineSample] {
        Self.ioQueue.sync {
            var result: [String: DailyBaselineSample] = [:]
            for key in dayKeys {
                let stored: CacheEnvelope<DailyBaselineSample>? = read(baselineURL(dayKey: key, isMock: isMock))
                if let sample = stored?.payload {
                    result[key] = sample
                }
            }
            return result
        }
    }

    func clearAll() {
        Self.ioQueue.async { [self] in
            guard fileManager.fileExists(atPath: baseDirectory.path) else { return }
            do {
                try fileManager.removeItem(at: baseDirectory)
            } catch {
                onFileError?("Não foi possível limpar o cache dos dias: \(error.localizedDescription)")
            }
        }
    }
}
