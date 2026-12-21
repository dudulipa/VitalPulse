import Foundation
import XCTest
@testable import VitalPulseWatch

/// Fase B1 — smoke tests compilados e executados no simulador watchOS.
final class WatchTargetSmokeTests: XCTestCase {
    func testMockSampleInitializesOnWatchOS() throws {
        let mock = WatchSyncSnapshot.mockSample(for: Date())

        XCTAssertTrue(mock.isMock)
        XCTAssertTrue((5...100).contains(mock.batteryLevel))
        XCTAssertEqual(mock.topContributors.count, 3)
        XCTAssertEqual(mock.compactStressBlocks.count, 48)
        XCTAssertEqual(mock.compactBatterySeries.count, 48)
        XCTAssertEqual(mock.radarCells.count, 4)
        XCTAssertEqual(mock.metricHistories?.count, 7)
        XCTAssertNotNil(mock.history(for: WatchMetricHistory.sleepID))
        XCTAssertTrue(["VFC (RMSSD)", "VFC (SDNN)"].contains(mock.hrvLabel))
        XCTAssertNotNil(mock.formattedSleepDuration.range(of: "^[0-9]+h [0-9]{2}m$", options: .regularExpression))
        XCTAssertLessThan(try mock.encodedJSON().count, 32_768)
    }

    func testWatchThemeOLEDPaletteAndStressBands() {
        XCTAssertEqual(WatchTheme.Hex.background, 0x000000)
        XCTAssertEqual(WatchTheme.Hex.surface, 0x141619)
        XCTAssertEqual(WatchTheme.Hex.surfaceElevated, 0x1C1F24)

        XCTAssertEqual(WatchTheme.StressBand(value: 0), .rest)
        XCTAssertEqual(WatchTheme.StressBand(value: 25), .rest)
        XCTAssertEqual(WatchTheme.StressBand(value: 40), .low)
        XCTAssertEqual(WatchTheme.StressBand(value: 60), .medium)
        XCTAssertEqual(WatchTheme.StressBand(value: 95), .high)
        XCTAssertEqual(WatchTheme.StressBand.allCases.count, 4)

        XCTAssertGreaterThan(WatchTheme.Metric.ringMaxDiameter, WatchTheme.Metric.ringDiameter)
        _ = WatchTheme.batteryColor(for: 5)
        _ = WatchTheme.batteryColor(for: 100)
        _ = WatchTheme.stressColor(for: nil)
    }

    func testLaunchArgumentsSelectScreenAndMockMode() {
        XCTAssertEqual(WatchScreen.parse(from: ["-watchScreen", "dashboard"]), .dashboard)
        XCTAssertEqual(WatchScreen.parse(from: ["-watchScreen", "monitor"]), .monitor)
        XCTAssertEqual(WatchScreen.parse(from: ["-watchScreen", "history_sleep"]), .historySleep)
        XCTAssertEqual(WatchScreen.parse(from: ["-watchScreen", "STRESS_DETAIL"]), .stressDetail)
        XCTAssertEqual(WatchScreen.parse(from: ["-watchScreen", "checkin"]), .checkin)
        XCTAssertEqual(WatchScreen.parse(from: ["-watchPage", "stress"]), .stressDetail)
        XCTAssertNil(WatchScreen.parse(from: ["-watchScreen"]))
        XCTAssertNil(WatchScreen.parse(from: []))
        XCTAssertGreaterThanOrEqual(WatchTheme.Metric.minTapTarget, 44)
        XCTAssertEqual(WatchSyncManager.parseDynamicTypeSize(from: ["-watchDynamicType", "xxxLarge"]), .xxxLarge)
        XCTAssertEqual(WatchSyncManager.parseDynamicTypeSize(from: ["-watchDynamicType", "accessibility1"]), .accessibility1)
        XCTAssertNil(WatchSyncManager.parseDynamicTypeSize(from: []))
    }

    // MARK: - Fase B2: estados de borda e check-in otimista

    @MainActor
    func testMockEdgeStatesDriveManagerState() {
        let tmp = FileManager.default.temporaryDirectory
        let calibrating = WatchSyncManager(
            arguments: ["-useMockData", "-watchMockEdgeState", "calibrating"],
            cacheURL: tmp.appendingPathComponent("edge-cal-\(UUID().uuidString).json"),
            activateSession: false
        )
        XCTAssertEqual(calibrating.snapshot?.isCalibrating, true)
        XCTAssertEqual(calibrating.snapshot?.calibrationProgressText, "Calibrando 4/14d")
        XCTAssertFalse(calibrating.isPhoneOffline)

        let now = Date()
        let disconnected = WatchSyncManager(
            arguments: ["-useMockData", "-watchMockEdgeState", "disconnected"],
            cacheURL: tmp.appendingPathComponent("edge-off-\(UUID().uuidString).json"),
            activateSession: false,
            now: now
        )
        XCTAssertNotNil(disconnected.snapshot, "Cards continuam visíveis com dados em cache")
        XCTAssertTrue(disconnected.isPhoneOffline)
        XCTAssertEqual(
            WatchSyncStatusFormatter.bannerText(lastSyncedAt: disconnected.lastSyncedAt, now: now),
            "Atualizado há 18m"
        )

        let waiting = WatchSyncManager(
            arguments: ["-useMockData", "-watchMockEdgeState", "waiting"],
            cacheURL: tmp.appendingPathComponent("edge-wait-\(UUID().uuidString).json"),
            activateSession: false
        )
        XCTAssertNil(waiting.snapshot)
        XCTAssertNil(waiting.lastSyncedAt)
    }

    @MainActor
    func testSaveCheckInUpdatesSnapshotOptimistically() {
        let manager = WatchSyncManager(
            arguments: ["-useMockData", "-watchMockEdgeState", "disconnected"],
            cacheURL: FileManager.default.temporaryDirectory.appendingPathComponent("checkin-\(UUID().uuidString).json"),
            activateSession: false
        )
        let hooper = HooperCheckIn(fatigue: 4, stress: 5, soreness: 6, sleepQuality: 7)
        manager.saveCheckIn(selectedTagIDs: ["alcohol"], hooper: hooper)

        XCTAssertEqual(manager.snapshot?.selectedTagIDs, ["alcohol"])
        XCTAssertEqual(manager.snapshot?.hooperCheckIn?.totalScore, 22)
        XCTAssertEqual(manager.checkInDelivery, .queued)
        XCTAssertEqual(manager.checkInDelivery.message, "Na fila para o iPhone")
    }

    @MainActor
    func testMockSyncManagerOpensWithSnapshotWithoutSession() {
        let cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("watch-smoke-\(UUID().uuidString).json")
        let manager = WatchSyncManager(
            arguments: ["-useMockData", "-watchScreen", "stress_detail"],
            cacheURL: cacheURL,
            activateSession: false
        )

        XCTAssertTrue(manager.isMockMode)
        XCTAssertEqual(manager.initialScreen, .stressDetail)
        XCTAssertNotNil(manager.snapshot)
        XCTAssertNotNil(manager.lastSyncedAt)
        XCTAssertEqual(manager.syncState, .idle)
    }

    @MainActor
    func testRealModeWithoutCacheWaitsForPhone() {
        let cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("watch-smoke-empty-\(UUID().uuidString).json")
        let manager = WatchSyncManager(arguments: [], cacheURL: cacheURL, activateSession: false)

        XCTAssertFalse(manager.isMockMode)
        XCTAssertEqual(manager.initialScreen, .dashboard)
        XCTAssertNil(manager.snapshot)
        XCTAssertNil(manager.lastSyncedAt)
        XCTAssertEqual(
            WatchSyncStatusFormatter.bannerText(lastSyncedAt: manager.lastSyncedAt, now: Date()),
            "Aguardando iPhone"
        )
    }

    @MainActor
    func testCachedSnapshotLoadsOnColdStart() throws {
        let cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("watch-smoke-cache-\(UUID().uuidString).json")
        let snapshot = WatchSyncSnapshot.mockSample(for: Date())
        let receivedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let envelope = WatchSnapshotCacheEnvelope(snapshot: snapshot, receivedAt: receivedAt)
        try WatchSyncSnapshot.makeEncoder().encode(envelope).write(to: cacheURL)
        defer { try? FileManager.default.removeItem(at: cacheURL) }
        // Aquece o JSONDecoder (o primeiro uso no processo de teste não representa o app).
        _ = try WatchSyncSnapshot.decode(from: snapshot.encodedJSON())

        let start = Date()
        let manager = WatchSyncManager(arguments: [], cacheURL: cacheURL, activateSession: false)
        let elapsed = Date().timeIntervalSince(start)

        XCTAssertEqual(manager.snapshot, snapshot)
        XCTAssertEqual(manager.lastSyncedAt, receivedAt)
        XCTAssertLessThan(elapsed, 0.1, "Abertura instantânea (< 100 ms) a partir do cache local")
    }

    // MARK: - Tema 8-Bit no Watch 42mm (Parte 2)

    @MainActor
    func testEightBitThemeFontsAndMockLaunchOnWatchOS() throws {
        let watchBundle = Bundle(for: WatchSyncManager.self)
        let uiAppFonts = watchBundle.object(forInfoDictionaryKey: "UIAppFonts") as? [String] ?? []
        XCTAssertTrue(uiAppFonts.contains("Silkscreen-Regular.ttf"), "Silkscreen-Regular.ttf ausente em Watch/Info.plist")
        XCTAssertTrue(uiAppFonts.contains("Silkscreen-Bold.ttf"), "Silkscreen-Bold.ttf ausente em Watch/Info.plist")

        XCTAssertNotNil(watchBundle.url(forResource: "Silkscreen-Regular", withExtension: "ttf"))
        XCTAssertNotNil(watchBundle.url(forResource: "Silkscreen-Bold", withExtension: "ttf"))

        let cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("watch-8bit-\(UUID().uuidString).json")
        let manager = WatchSyncManager(
            arguments: ["-useMockData", "-watchScreen", "battery_detail", "-appTheme", "eightBit"],
            cacheURL: cacheURL,
            activateSession: false
        )

        XCTAssertEqual(manager.visualTheme, .eightBit)
        XCTAssertEqual(manager.initialScreen, .batteryDetail)
        XCTAssertEqual(manager.snapshot?.themeAccentModeRaw, "eightBit")
        XCTAssertLessThan(try XCTUnwrap(manager.snapshot?.encodedJSON().count), 32_768)
        XCTAssertEqual(WatchTheme.Hex.eightBitBackground, 0x0C0F1A)
        XCTAssertEqual(WatchTheme.Hex.eightBitBorder, 0x3E4E78)
    }
}
