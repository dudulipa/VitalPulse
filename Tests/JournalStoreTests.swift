import Foundation
import XCTest
@testable import VitalPulse

final class JournalStoreTests: XCTestCase {
    private var tempDir: URL!
    private var calendar: Calendar!

    override func setUp() {
        super.setUp()
        self.tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseJournalTests-\(UUID().uuidString)", isDirectory: true)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        self.calendar = cal
    }

    override func tearDown() {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        super.tearDown()
    }

    // MARK: - 1. Persistência em disco entre instâncias

    func testPersistenceAcrossStoreInstances() {
        let store1 = JournalStore(baseURL: tempDir)
        var customGoals = UserGoals.default
        customGoals.sleepTargetMinutes = 450 // 7h 30m
        customGoals.stepsTarget = 10_500
        customGoals.activeEnergyTargetKcal = 650
        customGoals.restingHRAlertThresholdBpm = 62
        store1.updateGoals(customGoals)

        store1.toggleTag("hydration_ok", for: "2026-06-15")
        store1.toggleTag("caffeine_late", for: "2026-06-15")
        store1.updateNote("Dia produtivo e boa hidratação.", for: "2026-06-15")

        // Recria uma nova instância apontando para o mesmo diretório
        let store2 = JournalStore(baseURL: tempDir)
        XCTAssertEqual(store2.goals, customGoals)
        XCTAssertEqual(store2.goals.formattedSleepTarget, "7h 30m")

        let entry = store2.entry(for: "2026-06-15")
        XCTAssertEqual(Set(entry.selectedTagIDs), Set(["hydration_ok", "caffeine_late"]))
        XCTAssertEqual(entry.note, "Dia produtivo e boa hidratação.")
    }

    // MARK: - 2. Toggle de tags isolado por data (dayKey)

    func testToggleTagsIsolatedByDayKey() {
        let store = JournalStore(baseURL: tempDir)

        store.toggleTag("alcohol", for: "2026-06-14")
        store.toggleTag("hydration_ok", for: "2026-06-15")
        store.toggleTag("stretching_mobility", for: "2026-06-15")

        // Desmarca uma tag apenas no dia 15
        store.toggleTag("hydration_ok", for: "2026-06-15")

        XCTAssertEqual(store.entry(for: "2026-06-14").selectedTagIDs, ["alcohol"])
        XCTAssertEqual(store.entry(for: "2026-06-15").selectedTagIDs, ["stretching_mobility"])
        XCTAssertTrue(store.entry(for: "2026-06-16").selectedTagIDs.isEmpty)
    }

    // MARK: - 3. Exportação e importação JSON (roundtrip completo)

    func testExportAndImportJSONRoundtrip() throws {
        let sourceStore = JournalStore(baseURL: tempDir.appendingPathComponent("src", isDirectory: true))
        sourceStore.updateGoals(
            UserGoals(
                sleepTargetMinutes: 510,
                stepsTarget: 12_000,
                activeEnergyTargetKcal: 700,
                restingHRAlertThresholdBpm: 60
            )
        )
        let t1 = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 10))!
        sourceStore.toggleTag("hydration_ok", for: "2026-06-15", now: t1)
        sourceStore.updateNote("Nota original", for: "2026-06-15", now: t1)

        let exportedData = try sourceStore.exportJSONData(now: t1)

        let targetStore = JournalStore(baseURL: tempDir.appendingPathComponent("dst", isDirectory: true))
        let report = try targetStore.importJSONData(exportedData, strategy: .replace, now: t1)

        XCTAssertEqual(report.strategy, .replace)
        XCTAssertEqual(report.importedEntriesCount, 1)
        XCTAssertEqual(report.totalEntriesAfterImport, 1)
        XCTAssertEqual(targetStore.goals, sourceStore.goals)
        XCTAssertEqual(targetStore.entries, sourceStore.entries)
    }

    // MARK: - 4. Estratégias .merge vs .replace

    func testImportMergeAndReplaceStrategies() throws {
        let older = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 9))!
        let newer = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 18))!

        // Store A (backup) tem dia 14 (novo) e dia 15 (mais recente)
        let backupStore = JournalStore(baseURL: tempDir.appendingPathComponent("backup", isDirectory: true))
        backupStore.toggleTag("late_meal", for: "2026-06-14", now: older)
        backupStore.toggleTag("hydration_ok", for: "2026-06-15", now: newer)
        backupStore.updateNote("Nota atualizada do backup", for: "2026-06-15", now: newer)
        let backupData = try backupStore.exportJSONData(now: newer)

        // Store B (local) tem dia 13 (exclusivo local) e dia 15 (mais antigo)
        let localStore = JournalStore(baseURL: tempDir.appendingPathComponent("local", isDirectory: true))
        localStore.toggleTag("muscle_soreness", for: "2026-06-13", now: older)
        localStore.toggleTag("alcohol", for: "2026-06-15", now: older)
        localStore.updateNote("Nota antiga local", for: "2026-06-15", now: older)

        // MERGE deve manter dia 13, adicionar dia 14 e atualizar dia 15 (updatedAt mais recente)
        let mergeReport = try localStore.importJSONData(backupData, strategy: .merge, now: newer)
        XCTAssertEqual(mergeReport.strategy, .merge)
        XCTAssertEqual(mergeReport.totalEntriesAfterImport, 3)
        XCTAssertEqual(localStore.entry(for: "2026-06-13").selectedTagIDs, ["muscle_soreness"])
        XCTAssertEqual(localStore.entry(for: "2026-06-14").selectedTagIDs, ["late_meal"])
        XCTAssertEqual(localStore.entry(for: "2026-06-15").note, "Nota atualizada do backup")

        // REPLACE deve descartar dia 13 e deixar apenas dias 14 e 15
        let replaceReport = try localStore.importJSONData(backupData, strategy: .replace, now: newer)
        XCTAssertEqual(replaceReport.strategy, .replace)
        XCTAssertEqual(replaceReport.totalEntriesAfterImport, 2)
        XCTAssertTrue(localStore.entry(for: "2026-06-13").isEmpty)
        XCTAssertEqual(localStore.entry(for: "2026-06-14").selectedTagIDs, ["late_meal"])
    }

    // MARK: - 5. Rejeição segura de JSON corrompido ou schemaVersion incompatível

    func testRejectCorruptedJSONAndIncompatibleSchemaWithoutDataLoss() {
        let store = JournalStore(baseURL: tempDir)
        store.toggleTag("hydration_ok", for: "2026-06-15")
        store.updateNote("Intacto", for: "2026-06-15")

        // JSON corrompido
        let badJSON = Data("{ not valid json".utf8)
        XCTAssertThrowsError(try store.importJSONData(badJSON, strategy: .replace)) { error in
            guard case JournalStoreError.invalidJSON = error else {
                XCTFail("Esperado JournalStoreError.invalidJSON, recebido: \(error)")
                return
            }
        }

        // schemaVersion incompatível (v99)
        let incompatiblePayload = JournalBackupPayload(
            schemaVersion: 99,
            exportedAt: Date(),
            appName: JournalBackupPayload.expectedAppName,
            goals: .default,
            entries: [:]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let incompatibleData = try! encoder.encode(incompatiblePayload)

        XCTAssertThrowsError(try store.importJSONData(incompatibleData, strategy: .replace)) { error in
            XCTAssertEqual(error as? JournalStoreError, .unsupportedSchemaVersion(99))
        }

        // Confirma que os dados existentes permaneceram 100% intactos
        XCTAssertEqual(store.entry(for: "2026-06-15").selectedTagIDs, ["hydration_ok"])
        XCTAssertEqual(store.entry(for: "2026-06-15").note, "Intacto")
    }

    // MARK: - 6. Integração da meta de sono personalizada no SleepScoreEngine

    func testCustomSleepGoalImpactsSleepScore() {
        let day = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15))!
        let sleep = RawSleepSummary(
            totalAsleepMinutes: 420, // 7h 00m
            remMinutes: 90,
            coreMinutes: 255,
            deepMinutes: 75,
            unspecifiedMinutes: 0,
            awakeMinutes: 10,
            inBedMinutes: 430,
            bedtimeStart: day,
            wakeTimeEnd: day.addingTimeInterval(430 * 60),
            selectedSourceDescription: "Apple Watch (prioritário)",
            rawSampleCount: 20
        )
        let raw = RawDayMetrics(
            date: day,
            steps: 8000,
            activeEnergyKcal: 500,
            basalEnergyKcal: 1700,
            restingHeartRateBpm: 54,
            heartRateSummary: .empty,
            heartRateSamples: [],
            sleepHeartRateAvgBpm: 51,
            hrvSamples: [TimedMetricSample(value: 62, date: day.addingTimeInterval(6 * 3600), sourceName: "Watch")],
            sleepSummary: sleep,
            respiratoryRateSummary: .empty,
            wristTemperatureCelsius: nil,
            wristTemperatureDate: nil,
            heartRateRecoveryBpm: nil,
            heartRateRecoveryDate: nil,
            workouts: [],
            recentWorkouts: [],
            metricErrors: [:],
            fetchedAt: day.addingTimeInterval(12 * 3600)
        )
        let baselines = BaselineEngine.compute(rawMetrics: raw, todayDailyLoad: 20, history: [], calendar: calendar)

        // Com meta de 7h 00m (420 min), dormir 7h 00m atinge 100% de duração
        let resultWith7hGoal = SleepScoreEngine.compute(
            rawMetrics: raw,
            baselines: baselines,
            targetSleepMinutes: 420
        )
        // Com meta de 9h 00m (540 min), dormir 7h 00m é ~78% de duração
        let resultWith9hGoal = SleepScoreEngine.compute(
            rawMetrics: raw,
            baselines: baselines,
            targetSleepMinutes: 540
        )

        XCTAssertEqual(resultWith7hGoal.targetSleepMinutes, 420)
        XCTAssertEqual(resultWith9hGoal.targetSleepMinutes, 540)
        XCTAssertEqual(resultWith7hGoal.durationScore, 100)
        XCTAssertLessThan(resultWith9hGoal.durationScore ?? 100, resultWith7hGoal.durationScore ?? 0)
        XCTAssertGreaterThan(resultWith7hGoal.score ?? 0, resultWith9hGoal.score ?? 0)
    }
}
