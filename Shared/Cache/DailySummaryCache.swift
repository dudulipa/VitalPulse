import Foundation

final class DailySummaryCache: @unchecked Sendable {
    static let currentSchemaVersion: Int = 4

    private struct CacheEnvelope<T: Codable>: Codable {
        let cacheSchemaVersion: Int
        let savedAt: Date
        let payload: T
    }

    private let baseDirectory: URL
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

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

    private func ensureDirectory(_ url: URL) {
        if !fileManager.fileExists(atPath: url.path) {
            try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        }
    }

    private func summaryURL(dayKey: String, isMock: Bool) -> URL {
        modeDirectory(isMock: isMock).appendingPathComponent("summary_\(dayKey).json")
    }

    private func baselineURL(dayKey: String, isMock: Bool) -> URL {
        modeDirectory(isMock: isMock).appendingPathComponent("baseline_\(dayKey).json")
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
        let dir = modeDirectory(isMock: summary.isMock)
        ensureDirectory(dir)
        let envelope = CacheEnvelope(
            cacheSchemaVersion: Self.currentSchemaVersion,
            savedAt: referenceNow,
            payload: summary
        )
        guard let data = try? encoder.encode(envelope) else { return }
        let url = summaryURL(dayKey: summary.dayKey, isMock: summary.isMock)
        try? data.write(to: url, options: [.atomic])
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
        let dayKey = DayKey.string(for: date, calendar: calendar)
        let url = summaryURL(dayKey: dayKey, isMock: isMock)
        guard let data = try? Data(contentsOf: url),
              let envelope = try? decoder.decode(CacheEnvelope<ComputedDaySummary>.self, from: data),
              envelope.cacheSchemaVersion == Self.currentSchemaVersion,
              envelope.payload.isMock == isMock else {
            return nil
        }
        return envelope.payload
    }

    func loadComputedSummaries(
        for dayKeys: [String],
        isMock: Bool
    ) -> [String: ComputedDaySummary] {
        var result: [String: ComputedDaySummary] = [:]
        for key in dayKeys {
            let url = summaryURL(dayKey: key, isMock: isMock)
            guard let data = try? Data(contentsOf: url),
                  let envelope = try? decoder.decode(CacheEnvelope<ComputedDaySummary>.self, from: data),
                  envelope.cacheSchemaVersion == Self.currentSchemaVersion,
                  envelope.payload.isMock == isMock else {
                continue
            }
            result[key] = envelope.payload
        }
        return result
    }

    func loadPreviousDayEndingBattery(
        before date: Date,
        isMock: Bool,
        referenceNow: Date = Date(),
        calendar: Calendar = .current
    ) -> Int? {
        let dayStart = calendar.startOfDay(for: date)
        guard let previousDay = calendar.date(byAdding: .day, value: -1, to: dayStart) else {
            return nil
        }
        if let summaryLeft = loadComputedSummary(
            for: previousDay,
            isMock: isMock,
            referenceNow: referenceNow,
            calendar: calendar
        )?.bodyBattery.left {
            return summaryLeft
        }

        let prevKey = DayKey.string(for: previousDay, calendar: calendar)
        if let sample = loadBaselineSamples(for: [prevKey], isMock: isMock)[prevKey] {
            return sample.batteryEndOfDay ?? sample.bodyBatteryLeft
        }
        return nil
    }

    // MARK: - Daily Baseline Samples

    func saveBaselineSamples(
        _ samples: [DailyBaselineSample],
        isMock: Bool,
        referenceNow: Date = Date(),
        calendar: Calendar = .current
    ) {
        let dir = modeDirectory(isMock: isMock)
        ensureDirectory(dir)

        for sample in samples {
            guard isClosedPastDay(sample.date, referenceNow: referenceNow, calendar: calendar) else {
                continue
            }
            let envelope = CacheEnvelope(
                cacheSchemaVersion: Self.currentSchemaVersion,
                savedAt: referenceNow,
                payload: sample
            )
            guard let data = try? encoder.encode(envelope) else { continue }
            let url = baselineURL(dayKey: sample.dayKey, isMock: isMock)
            try? data.write(to: url, options: [.atomic])
        }
    }

    func loadBaselineSamples(
        for dayKeys: [String],
        isMock: Bool
    ) -> [String: DailyBaselineSample] {
        var result: [String: DailyBaselineSample] = [:]
        for key in dayKeys {
            let url = baselineURL(dayKey: key, isMock: isMock)
            guard let data = try? Data(contentsOf: url),
                  let envelope = try? decoder.decode(CacheEnvelope<DailyBaselineSample>.self, from: data),
                  envelope.cacheSchemaVersion == Self.currentSchemaVersion else {
                continue
            }
            result[key] = envelope.payload
        }
        return result
    }

    func clearAll() {
        if fileManager.fileExists(atPath: baseDirectory.path) {
            try? fileManager.removeItem(at: baseDirectory)
        }
    }
}
