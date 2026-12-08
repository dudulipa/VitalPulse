import Foundation
import XCTest
@testable import VitalPulse

/// Fase B2 — check-in bidirecional Watch → iPhone (`WatchCheckInPayload` + merge no `JournalStore`).
final class WatchBidirectionalCheckInTests: XCTestCase {
    private var tempDir: URL!
    private let dayKey = "2026-06-15"
    private let base = Date(timeIntervalSince1970: 1_781_510_400) // 2026-06-15 08:00 UTC

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("WatchCheckInTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    private func makeStore() -> JournalStore {
        JournalStore(baseURL: tempDir)
    }

    private func payload(
        tags: [String] = ["alcohol", "late_meal"],
        hooper: HooperCheckIn? = HooperCheckIn(fatigue: 5, stress: 4, soreness: 6, sleepQuality: 3),
        at date: Date
    ) -> WatchCheckInPayload {
        WatchCheckInPayload(dayKey: dayKey, selectedTagIDs: tags, hooperCheckIn: hooper, clientTimestamp: date)
    }

    // MARK: 1. Codable e retrocompatibilidade

    func testPayloadRoundTripsThroughJSONAndTransportDictionary() throws {
        let original = payload(at: base)
        let decoded = try WatchCheckInPayload.decode(from: original.encodedJSON())
        XCTAssertEqual(decoded, original)
        XCTAssertEqual(decoded.schemaVersion, WatchCheckInPayload.currentSchemaVersion)
        XCTAssertEqual(decoded.hooperCheckIn?.totalScore, 18)

        let message = try XCTUnwrap(WatchSyncTransport.checkInMessage(original))
        XCTAssertEqual(message[WatchSyncTransport.actionKey] as? String, "checkIn")
        XCTAssertTrue(message[WatchSyncTransport.checkInKey] is Data, "Dicionário plist-compatível (Data)")
        XCTAssertEqual(WatchSyncTransport.checkIn(from: message), original)
        XCTAssertNil(WatchSyncTransport.checkIn(from: WatchSyncTransport.refreshRequestMessage))
        XCTAssertLessThan(try original.encodedJSON().count, 1_024)
    }

    func testPartialJSONDecodesWithSafeDefaults() throws {
        let partial = #"{"dayKey":"2026-06-15","clientTimestamp":1781510400,"futureField":true}"#
        let decoded = try WatchCheckInPayload.decode(from: Data(partial.utf8))
        XCTAssertEqual(decoded.dayKey, dayKey)
        XCTAssertTrue(decoded.selectedTagIDs.isEmpty)
        XCTAssertNil(decoded.hooperCheckIn)
        XCTAssertEqual(decoded.schemaVersion, 1)
        XCTAssertTrue(decoded.isValid)

        let empty = try WatchCheckInPayload.decode(from: Data("{}".utf8))
        XCTAssertFalse(empty.isValid, "Payload sem dia/timestamp nunca é aplicado")

        let newer = try WatchCheckInPayload.decode(from: Data(#"{"schemaVersion":3,"dayKey":"x","clientTimestamp":1}"#.utf8))
        XCTAssertEqual(newer.schemaVersion, 3)
    }

    func testHooperValuesAreClampedAndDuplicateTagsRemoved() throws {
        let json = #"{"dayKey":"2026-06-15","clientTimestamp":1781510400,"selectedTagIDs":["alcohol","alcohol"],"hooperCheckIn":{"fatigue":0,"stress":9}}"#
        let decoded = try WatchCheckInPayload.decode(from: Data(json.utf8))
        XCTAssertEqual(decoded.selectedTagIDs, ["alcohol"])
        XCTAssertEqual(decoded.hooperCheckIn?.fatigue, 1)
        XCTAssertEqual(decoded.hooperCheckIn?.stress, 7)
        XCTAssertNil(decoded.hooperCheckIn?.totalScore, "Soma 4–28 só com os 4 eixos preenchidos")

        let emptyHooper = WatchCheckInPayload(dayKey: dayKey, selectedTagIDs: [], hooperCheckIn: HooperCheckIn(), clientTimestamp: base)
        XCTAssertNil(emptyHooper.hooperCheckIn)
    }

    // MARK: 2. Merge não destrutivo

    func testWatchCheckInPreservesPhoneNoteAndFeelingScores() {
        let store = makeStore()
        store.updateNote("Anotação digitada no iPhone", for: dayKey, now: base)
        store.updateMorningFeeling(4, for: dayKey, now: base)
        store.updateEveningFeeling(2, for: dayKey, now: base)
        store.toggleTag("hydration_ok", for: dayKey, now: base)

        let watch = payload(at: base.addingTimeInterval(600))
        XCTAssertTrue(store.applyWatchCheckIn(watch))

        let entry = store.entry(for: dayKey)
        XCTAssertEqual(entry.selectedTagIDs, ["alcohol", "late_meal"])
        XCTAssertEqual(entry.hooperCheckIn, watch.hooperCheckIn)
        XCTAssertEqual(entry.note, "Anotação digitada no iPhone")
        XCTAssertEqual(entry.morningFeelingScore, 4)
        XCTAssertEqual(entry.eveningFeelingScore, 2)
        XCTAssertEqual(entry.updatedAt, watch.clientTimestamp)

        // Persistido em disco: um novo store lê o mesmo resultado.
        let reloaded = makeStore().entry(for: dayKey)
        XCTAssertEqual(reloaded.note, "Anotação digitada no iPhone")
        XCTAssertEqual(reloaded.selectedTagIDs, ["alcohol", "late_meal"])
        XCTAssertEqual(reloaded.hooperCheckIn?.totalScore, 18)
    }

    func testCheckInCreatesEntryWhenDayIsEmpty() {
        let store = makeStore()
        XCTAssertTrue(store.applyWatchCheckIn(payload(at: base)))
        let entry = store.entry(for: dayKey)
        XCTAssertEqual(entry.selectedTagIDs, ["alcohol", "late_meal"])
        XCTAssertEqual(entry.note, "")
        XCTAssertNil(entry.morningFeelingScore)
    }

    func testClearingFromWatchKeepsEntryWithPhoneNote() {
        let store = makeStore()
        store.updateNote("Nota", for: dayKey, now: base)
        XCTAssertTrue(store.applyWatchCheckIn(payload(tags: [], hooper: nil, at: base.addingTimeInterval(60))))
        let entry = store.entry(for: dayKey)
        XCTAssertTrue(entry.selectedTagIDs.isEmpty)
        XCTAssertNil(entry.hooperCheckIn)
        XCTAssertEqual(entry.note, "Nota")
        XCTAssertNotNil(store.entries[dayKey], "Registro com nota nunca é apagado")
    }

    // MARK: 3. Conflito por timestamp

    func testOlderPayloadIsIgnored() {
        let store = makeStore()
        store.toggleTag("hydration_ok", for: dayKey, now: base)
        store.updateHooperCheckIn(HooperCheckIn(fatigue: 2, stress: 2, soreness: 2, sleepQuality: 2), for: dayKey, now: base)

        let stale = payload(at: base.addingTimeInterval(-300))
        XCTAssertFalse(store.applyWatchCheckIn(stale))

        let entry = store.entry(for: dayKey)
        XCTAssertEqual(entry.selectedTagIDs, ["hydration_ok"])
        XCTAssertEqual(entry.hooperCheckIn?.totalScore, 8)
        XCTAssertEqual(entry.updatedAt, base)
    }

    func testNewerPayloadUpdatesTagsAndHooperAndEqualTimestampWins() {
        let store = makeStore()
        store.toggleTag("hydration_ok", for: dayKey, now: base)

        XCTAssertTrue(store.applyWatchCheckIn(payload(tags: ["alcohol"], at: base)), "Empate (>=) aplica")
        XCTAssertEqual(store.entry(for: dayKey).selectedTagIDs, ["alcohol"])

        let newer = payload(tags: ["feeling_sick"], hooper: HooperCheckIn(fatigue: 7, stress: 7, soreness: 7, sleepQuality: 7), at: base.addingTimeInterval(900))
        XCTAssertTrue(store.applyWatchCheckIn(newer))
        XCTAssertEqual(store.entry(for: dayKey).selectedTagIDs, ["feeling_sick"])
        XCTAssertEqual(store.entry(for: dayKey).hooperCheckIn?.totalScore, 28)

        // Um check-in antigo que chega depois (fila FIFO atrasada) não desfaz o mais novo.
        XCTAssertFalse(store.applyWatchCheckIn(payload(tags: ["alcohol"], at: base.addingTimeInterval(450))))
        XCTAssertEqual(store.entry(for: dayKey).selectedTagIDs, ["feeling_sick"])
    }

    func testInvalidPayloadIsNeverApplied() {
        let store = makeStore()
        let invalid = WatchCheckInPayload(dayKey: "", selectedTagIDs: ["alcohol"], hooperCheckIn: nil, clientTimestamp: base)
        XCTAssertFalse(store.applyWatchCheckIn(invalid))
        XCTAssertTrue(store.entries.isEmpty)
    }

    // MARK: Snapshot otimista e estados de borda

    func testSnapshotApplyingCheckInAndBudget() throws {
        let calendar = Calendar.current
        let date = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!
        let mock = WatchSyncSnapshot.mockSample(for: date, calendar: calendar)
        let check = WatchCheckInPayload(
            dayKey: mock.dayKey,
            selectedTagIDs: HabitTagDefinition.defaultCatalog.map(\.id),
            hooperCheckIn: HooperCheckIn(fatigue: 7, stress: 7, soreness: 7, sleepQuality: 7),
            clientTimestamp: date
        )
        let updated = mock.applyingCheckIn(check)
        XCTAssertEqual(updated.selectedTagIDs.count, HabitTagDefinition.defaultCatalog.count)
        XCTAssertEqual(updated.hooperCheckIn?.totalScore, 28)
        XCTAssertEqual(updated.journalUpdatedAt, date)
        XCTAssertEqual(updated.batteryLevel, mock.batteryLevel)
        XCTAssertLessThan(try updated.encodedJSON().count, WatchSyncSnapshot.maxPayloadBytes)

        let otherDay = WatchCheckInPayload(dayKey: "1999-01-01", selectedTagIDs: ["alcohol"], hooperCheckIn: nil, clientTimestamp: date)
        XCTAssertEqual(mock.applyingCheckIn(otherDay), mock, "Check-in de outro dia não altera o snapshot")
    }

    func testMockEdgeStatesAreDeterministic() throws {
        let date = Date(timeIntervalSince1970: 1_781_524_800)
        XCTAssertEqual(WatchMockEdgeState.parse(from: ["-watchMockEdgeState", "Calibrating"]), .calibrating)
        XCTAssertEqual(WatchMockEdgeState.parse(from: ["-watchMockEdgeState"]), WatchMockEdgeState.standard)
        XCTAssertEqual(WatchMockEdgeState.parse(from: []), WatchMockEdgeState.standard)

        let calibrating = try XCTUnwrap(WatchSyncSnapshot.mockSample(for: date, edgeState: .calibrating))
        XCTAssertTrue(calibrating.isCalibrating)
        XCTAssertEqual(calibrating.calibrationProgressText, "Calibrando 4/14d")
        XCTAssertTrue((5...100).contains(calibrating.batteryLevel), "Bateria provisória sempre visível")
        XCTAssertLessThan(try calibrating.encodedJSON().count, WatchSyncSnapshot.maxPayloadBytes)

        XCTAssertNil(WatchSyncSnapshot.mockSample(for: date, edgeState: .waiting))
        XCTAssertEqual(WatchSyncSnapshot.mockSample(for: date, edgeState: .disconnected), WatchSyncSnapshot.mockSample(for: date))
        XCTAssertEqual(WatchMockEdgeState.disconnected.mockMinutesSinceSync, 18)
        XCTAssertEqual(
            WatchSyncStatusFormatter.bannerText(lastSyncedAt: date.addingTimeInterval(-18 * 60), now: date),
            "Atualizado há 18m"
        )
    }
}
