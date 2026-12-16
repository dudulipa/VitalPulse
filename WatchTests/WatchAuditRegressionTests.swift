import Foundation
import XCTest
@testable import VitalPulseWatch

/// Auditoria: resposta/contexto atrasado (inclusive de ontem) nunca sobrescreve o snapshot mais novo no relógio.
final class WatchAuditRegressionTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchAuditRegressionTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: tempDir)
        try super.tearDownWithError()
    }

    @MainActor
    func testOutOfOrderSnapshotsNeverReplaceNewerOnes() throws {
        let manager = WatchSyncManager(
            arguments: [],
            cacheURL: tempDir.appendingPathComponent("snapshot.json"),
            activateSession: false
        )
        let calendar = Calendar.current
        let base = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 9)))
        let yesterday = try XCTUnwrap(calendar.date(byAdding: .day, value: -1, to: base))

        let today = WatchSyncSnapshot.mockSample(for: base, calendar: calendar)
        var lateYesterday = WatchSyncSnapshot.mockSample(for: yesterday, calendar: calendar)
        lateYesterday.generatedAt = base.addingTimeInterval(3600)
        var olderToday = today
        olderToday.generatedAt = today.generatedAt.addingTimeInterval(-60)
        olderToday.batteryLevel = 12
        var newerToday = today
        newerToday.generatedAt = today.generatedAt.addingTimeInterval(60)
        newerToday.batteryLevel = 42

        manager.apply(today)
        XCTAssertEqual(manager.snapshot, today)

        manager.apply(lateYesterday)
        XCTAssertEqual(manager.snapshot, today, "Contexto atrasado de ontem não volta o relógio para ontem")

        manager.apply(olderToday)
        XCTAssertEqual(manager.snapshot, today, "Resposta fora de ordem do mesmo dia é ignorada")

        manager.apply(newerToday)
        XCTAssertEqual(manager.snapshot, newerToday)
    }

    /// "Atualizado há…" conta desde o cálculo no iPhone: contexto antigo reenviado agora não vira "Atualizado agora".
    @MainActor
    func testSyncBannerUsesPhoneComputeTimeNotArrivalTime() throws {
        let manager = WatchSyncManager(
            arguments: [],
            cacheURL: tempDir.appendingPathComponent("banner.json"),
            activateSession: false
        )
        let now = Date()
        var snapshot = WatchSyncSnapshot.mockSample(for: now)
        snapshot.generatedAt = now.addingTimeInterval(-40 * 60)

        manager.apply(snapshot, receivedAt: now)
        XCTAssertEqual(manager.lastSyncedAt, snapshot.generatedAt)
        XCTAssertEqual(WatchSyncStatusFormatter.bannerText(lastSyncedAt: manager.lastSyncedAt, now: now), "Atualizado há 40m")

        // Reenvio do mesmo dado mais velho minutos depois não "renova" o banner.
        var older = snapshot
        older.generatedAt = now.addingTimeInterval(-90 * 60)
        manager.apply(older, receivedAt: now.addingTimeInterval(120))
        XCTAssertEqual(manager.lastSyncedAt, snapshot.generatedAt)
    }
}
