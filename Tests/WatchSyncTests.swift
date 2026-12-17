import Foundation
import XCTest
@testable import VitalPulse

/// Fase B1 — contrato iPhone → Apple Watch (`WatchSyncSnapshot`).
final class WatchSyncTests: XCTestCase {
    private var calendar: Calendar!
    private var referenceDate: Date!

    override func setUp() {
        super.setUp()
        calendar = Calendar.current
        referenceDate = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12, minute: 0))!
    }

    private let durationPattern = "^[0-9]+h [0-9]{2}m$"

    // MARK: - Codable

    func testMockSnapshotRoundTripsThroughJSON() throws {
        let snapshot = WatchSyncSnapshot.mockSample(for: referenceDate, calendar: calendar)
        let data = try snapshot.encodedJSON()
        let decoded = try WatchSyncSnapshot.decode(from: data)

        XCTAssertEqual(decoded, snapshot)
        XCTAssertEqual(decoded.schemaVersion, WatchSyncSnapshot.currentSchemaVersion)
        XCTAssertEqual(decoded.dayKey, DayKey.string(for: referenceDate, calendar: calendar))
        XCTAssertTrue(decoded.isMock)
    }

    /// O Watch mostra a hora do Stress "Atual" (ex.: "Hoje · 14:30"); snapshots antigos sem o campo continuam valendo.
    func testCurrentStressTimeRoundTripsAndIsOptional() throws {
        var snapshot = WatchSyncSnapshot.mockSample(for: referenceDate, calendar: calendar)
        let blockTime = Date(timeIntervalSince1970: floor(referenceDate.timeIntervalSince1970) + 14 * 3600 + 30 * 60)
        snapshot.currentStressTime = blockTime
        let decoded = try WatchSyncSnapshot.decode(from: try snapshot.encodedJSON())
        XCTAssertEqual(decoded.currentStressTime, blockTime)

        let partialJSON = #"{"dayKey":"2026-06-15","currentStress":40}"#
        XCTAssertNil(try WatchSyncSnapshot.decode(from: Data(partialJSON.utf8)).currentStressTime)
    }

    func testDecodingIsBackwardCompatibleWithMissingFields() throws {
        let partialJSON = #"{"dayKey":"2026-06-15","batteryLevel":250,"futureFieldFromNewerPhone":"ignored"}"#
        let decoded = try WatchSyncSnapshot.decode(from: Data(partialJSON.utf8))

        XCTAssertEqual(decoded.dayKey, "2026-06-15")
        XCTAssertEqual(decoded.batteryLevel, 100, "Bateria sempre limitada a 5–100")
        XCTAssertEqual(decoded.schemaVersion, 1)
        XCTAssertEqual(decoded.hrvLabel, "VFC (SDNN)")
        XCTAssertEqual(decoded.formattedSleepDuration, "0h 00m")
        XCTAssertTrue(decoded.topContributors.isEmpty)
        XCTAssertTrue(decoded.compactStressBlocks.isEmpty)
        XCTAssertTrue(decoded.compactBatterySeries.isEmpty)
        XCTAssertTrue(decoded.radarCells.isEmpty)
        XCTAssertNil(decoded.hooperCheckIn)
        XCTAssertNil(decoded.journalUpdatedAt)
        XCTAssertNil(decoded.metricHistories)
        XCTAssertNil(decoded.wristTempCelsius)
        XCTAssertTrue(decoded.hasBiometricData)
        XCTAssertFalse(decoded.epocActive)
    }

    func testDecodingEmptyObjectNeverThrows() throws {
        let decoded = try WatchSyncSnapshot.decode(from: Data("{}".utf8))
        XCTAssertEqual(decoded.batteryLevel, WatchSyncSnapshot.minBattery)
        XCTAssertEqual(decoded.generatedAt, .distantPast)
    }

    func testNewerSchemaVersionIsPreservedOnDecode() throws {
        let json = #"{"schemaVersion":7,"dayKey":"2026-06-15","batteryLevel":3}"#
        let decoded = try WatchSyncSnapshot.decode(from: Data(json.utf8))
        XCTAssertEqual(decoded.schemaVersion, 7)
        XCTAssertEqual(decoded.batteryLevel, 5, "Bateria sempre limitada a 5–100")
    }

    // MARK: - Orçamento < 32 KB

    func testFullPayloadStaysUnder32KB() throws {
        let longText = String(repeating: "Recuperação ", count: 12)
        let contributors = (0..<5).map { index in
            BatteryContributor(
                id: "factor-\(index)",
                label: "\(longText) \(index)",
                symbolName: "bed.double.fill",
                pointsDelta: index.isMultiple(of: 2) ? 30 : -20,
                detailText: longText
            )
        }
        let stress = (0..<60).map { CompactStressPoint(index: $0, value: ($0 * 7) % 101, isWorkout: $0 % 11 == 0) }
        let battery = (0..<60).map { CompactBatteryPoint(index: $0, level: 100 - $0) }
        let cells = WatchSyncSnapshot.makeRadarCells(
            hrvLabel: "VFC (RMSSD)",
            hrvValueMs: 48.3,
            nocturnalHRBpm: 51,
            respiratoryRate: 14.6,
            wristTempDelta: -0.2,
            deviatingMarkers: ["VFC (RMSSD)", "FCR noturna"]
        )

        let snapshot = WatchSyncSnapshot(
            dayKey: "2026-06-15",
            generatedAt: referenceDate,
            isMock: false,
            themeAccentModeRaw: "megaDark",
            batteryLevel: 64,
            batteryCharged: 61,
            batteryDrained: 47,
            confidenceBadge: "Confiança Média",
            isCalibrating: true,
            calibrationProgressText: "Calibrando 9/14d",
            topContributors: contributors,
            compactBatterySeries: battery,
            sleepScore: 77,
            formattedSleepDuration: "6h 48m",
            hrvLabel: "VFC (RMSSD)",
            hrvValueMs: 48.3,
            hrvStatusLabel: "Abaixo da faixa",
            restingHRBpm: 55,
            nocturnalLowestHRBpm: 51,
            respiratoryRateBrpm: 14.6,
            wristTempDeltaCelsius: -0.2,
            radarStatusIsElevated: true,
            radarConsecutiveNights: 2,
            radarHeadline: "Sinais de sobrecarga fisiológica (2 noites)",
            radarCells: cells,
            currentStress: 42,
            averageStress: 35,
            highestStress: 88,
            epocActive: true,
            compactStressBlocks: stress,
            selectedTagIDs: ["alcohol", "late_meal", "caffeine", "travel"],
            hooperCheckIn: HooperCheckIn(fatigue: 4, stress: 3, soreness: 5, sleepQuality: 2),
            journalUpdatedAt: referenceDate,
            metricHistories: WatchSyncSnapshot.mockMetricHistories()
        )

        XCTAssertEqual(snapshot.compactStressBlocks.count, 48, "Máx. 48 blocos de 30 min")
        XCTAssertEqual(snapshot.compactBatterySeries.count, 48, "Máx. 48 pontos de 30 min")
        XCTAssertEqual(snapshot.topContributors.count, 3, "Máx. Top 3 fatores")
        XCTAssertEqual(snapshot.radarCells.count, 4)
        XCTAssertEqual(snapshot.metricHistories?.count, 7)
        XCTAssertTrue(snapshot.metricHistories?.allSatisfy { $0.recentPoints.count <= 14 && $0.trends.count <= 5 } ?? false)

        let data = try snapshot.encodedJSON()
        XCTAssertLessThan(data.count, 32_768, "Payload completo deve ficar < 32 KB (atual: \(data.count) bytes)")
        XCTAssertTrue(snapshot.fitsPayloadBudget)

        let payload = WatchSyncTransport.payload(snapshotData: data)
        XCTAssertEqual(payload[WatchSyncTransport.statusKey] as? String, WatchSyncTransport.statusOK)
        XCTAssertEqual(WatchSyncTransport.snapshot(from: payload), snapshot)

        let plistData = try PropertyListSerialization.data(fromPropertyList: payload, format: .binary, options: 0)
        XCTAssertLessThan(plistData.count, 32_768, "applicationContext (plist) também < 32 KB")
    }

    func testMockSampleIsCompleteAndWithinBudget() throws {
        let mock = WatchSyncSnapshot.mockSample(for: referenceDate, calendar: calendar)
        XCTAssertEqual(mock.compactStressBlocks.count, 48)
        XCTAssertEqual(mock.compactBatterySeries.count, 48)
        XCTAssertEqual(mock.topContributors.count, 3)
        XCTAssertEqual(mock.radarCells.count, 4)
        XCTAssertEqual(mock.metricHistories?.count, 7)
        XCTAssertNotNil(mock.history(for: WatchMetricHistory.sleepID))
        XCTAssertNotNil(mock.history(for: WatchMetricHistory.hrvID))
        XCTAssertNotNil(mock.history(for: WatchMetricHistory.restingHRID))
        XCTAssertNotNil(mock.history(for: WatchMetricHistory.respiratoryRateID))
        XCTAssertNotNil(mock.history(for: WatchMetricHistory.wristTempID))
        XCTAssertNotNil(mock.history(for: WatchMetricHistory.batteryID))
        XCTAssertNotNil(mock.history(for: WatchMetricHistory.stressID))
        XCTAssertEqual(mock.history(for: WatchMetricHistory.sleepID)?.recentPoints.count, 14)
        XCTAssertEqual(mock.history(for: WatchMetricHistory.sleepID)?.trends.count, 5)
        XCTAssertTrue((5...100).contains(mock.batteryLevel))
        XCTAssertTrue(mock.compactBatterySeries.allSatisfy { (5...100).contains($0.level) })
        XCTAssertLessThan(try mock.encodedJSON().count, 32_768)
        XCTAssertEqual(mock, WatchSyncSnapshot.mockSample(for: referenceDate, calendar: calendar), "Mock determinístico")
    }

    func testNoSnapshotPayloadReportsStatus() {
        let payload = WatchSyncTransport.payload(snapshotData: nil)
        XCTAssertEqual(payload[WatchSyncTransport.statusKey] as? String, WatchSyncTransport.statusNoSnapshot)
        XCTAssertNil(WatchSyncTransport.snapshot(from: payload))
        XCTAssertEqual(
            WatchSyncTransport.refreshRequestMessage[WatchSyncTransport.actionKey] as? String,
            "requestRefresh"
        )
    }

    // MARK: - Convenções "Xh YYm" e rótulos de VFC

    func testDurationFormattingIsStrictHoursMinutes() {
        XCTAssertEqual(WatchSyncSnapshot.formatDuration(minutes: 435), "7h 15m")
        XCTAssertEqual(WatchSyncSnapshot.formatDuration(minutes: 45), "0h 45m")
        XCTAssertEqual(WatchSyncSnapshot.formatDuration(minutes: 0), "0h 00m")
        XCTAssertEqual(WatchSyncSnapshot.formatDuration(minutes: 488), "8h 08m")
        XCTAssertEqual(WatchSyncSnapshot.formatDuration(minutes: -10), "0h 00m")

        let mock = WatchSyncSnapshot.mockSample(for: referenceDate, calendar: calendar)
        XCTAssertNotNil(mock.formattedSleepDuration.range(of: durationPattern, options: .regularExpression))
    }

    func testHRVLabelsAreAlwaysExplicitSDNNOrRMSSD() {
        XCTAssertEqual(WatchSyncSnapshot.normalizedHRVLabel("VFC (RMSSD)"), "VFC (RMSSD)")
        XCTAssertEqual(WatchSyncSnapshot.normalizedHRVLabel("rmssd"), "VFC (RMSSD)")
        XCTAssertEqual(WatchSyncSnapshot.normalizedHRVLabel("VFC (SDNN)"), "VFC (SDNN)")
        XCTAssertEqual(WatchSyncSnapshot.normalizedHRVLabel(nil), "VFC (SDNN)")
        XCTAssertEqual(WatchSyncSnapshot.normalizedHRVLabel("HRV"), "VFC (SDNN)")

        let generic = WatchSyncSnapshot(
            dayKey: "2026-06-15",
            generatedAt: referenceDate,
            isMock: false,
            batteryLevel: 50,
            batteryCharged: 10,
            batteryDrained: 10,
            confidenceBadge: "Confiança Alta",
            isCalibrating: false,
            hrvLabel: "HRV"
        )
        XCTAssertEqual(generic.hrvLabel, "VFC (SDNN)")
        XCTAssertFalse(generic.isRMSSD)

        let cells = WatchSyncSnapshot.makeRadarCells(
            hrvLabel: "VFC (RMSSD)",
            hrvValueMs: nil,
            nocturnalHRBpm: nil,
            respiratoryRate: nil,
            wristTempDelta: nil,
            deviatingMarkers: ["VFC (RMSSD)"]
        )
        XCTAssertEqual(cells.first?.title, "VFC (RMSSD)")
        XCTAssertEqual(cells.map(\.title), ["VFC (RMSSD)", "FC Noturna", "Respiração", "Temp. Pulso"])
        XCTAssertFalse(cells[0].isDeviating, "Sem leitura nunca é marcado como fora da faixa")
        XCTAssertEqual(cells[0].statusText, "Sem leitura")
    }

    // MARK: - Builder sobre o pipeline v3 real (MockDataSource)

    func testSnapshotBuiltFromBiometricPipelineHonorsProductConventions() async throws {
        let source = MockDataSource(scenario: .normal)
        let raw = await source.fetchRawMetrics(for: referenceDate)
        let history = await source.fetchBaselineHistory(endingAt: calendar.startOfDay(for: referenceDate), days: 60)
        let summary = BiometricPipeline.compute(
            rawMetrics: raw,
            history: history,
            previousDayEndingBattery: 55,
            isMock: true,
            targetSleepMinutes: UserGoals.default.sleepTargetMinutes,
            cachedHistoryDaysCount: 0,
            fetchedHistoryDaysCount: history.count,
            now: referenceDate,
            calendar: calendar
        )
        let journal = DailyJournalEntry(
            dayKey: summary.dayKey,
            selectedTagIDs: ["caffeine"],
            note: "nota local do iPhone",
            updatedAt: referenceDate,
            hooperCheckIn: HooperCheckIn(fatigue: 2, stress: 3, soreness: 2, sleepQuality: 3)
        )

        let snapshot = WatchSyncSnapshot.make(
            summary: summary,
            rawMetrics: raw,
            journalEntry: journal,
            hasBiometricData: true,
            themeAccentModeRaw: "darkGray",
            historySamples: history,
            generatedAt: referenceDate,
            calendar: calendar
        )

        XCTAssertEqual(snapshot.dayKey, summary.dayKey)
        XCTAssertEqual(snapshot.batteryLevel, WatchSyncSnapshot.clampBattery(summary.bodyBattery.left))
        XCTAssertEqual(snapshot.batteryCharged, summary.bodyBattery.charged)
        XCTAssertEqual(snapshot.batteryDrained, summary.bodyBattery.drained)
        XCTAssertEqual(snapshot.confidenceBadge, summary.bodyBattery.confidenceLevel.badgeText)
        XCTAssertLessThanOrEqual(snapshot.topContributors.count, 3)
        XCTAssertLessThanOrEqual(snapshot.compactStressBlocks.count, 48)
        XCTAssertLessThanOrEqual(snapshot.compactBatterySeries.count, 48)
        XCTAssertTrue(["VFC (RMSSD)", "VFC (SDNN)"].contains(snapshot.hrvLabel))
        XCTAssertNotNil(snapshot.formattedSleepDuration.range(of: durationPattern, options: .regularExpression))
        XCTAssertEqual(
            snapshot.formattedSleepDuration,
            DurationFormatter.formatHoursMinutes(totalMinutes: summary.sleepScore.totalAsleepMinutes)
        )
        XCTAssertEqual(snapshot.radarCells.count, 4)
        XCTAssertEqual(snapshot.radarCells.first?.title, snapshot.hrvLabel)
        XCTAssertEqual(snapshot.radarStatusIsElevated, summary.physiologicalRadar.status.isElevated)
        XCTAssertEqual(snapshot.currentStress, summary.stress.current)
        XCTAssertEqual(snapshot.selectedTagIDs, ["caffeine"])
        XCTAssertEqual(snapshot.hooperCheckIn?.totalScore, 10)
        XCTAssertEqual(snapshot.journalUpdatedAt, referenceDate)
        XCTAssertEqual(snapshot.themeAccentModeRaw, "darkGray")
        XCTAssertEqual(snapshot.metricHistories?.count, 7)
        let hrvHist = try XCTUnwrap(snapshot.history(for: WatchMetricHistory.hrvID))
        XCTAssertTrue(["VFC (RMSSD)", "VFC (SDNN)"].contains(hrvHist.title))
        XCTAssertEqual(hrvHist.recentPoints.count, 14)
        XCTAssertEqual(hrvHist.trends.count, 5)
        let sleepHist = try XCTUnwrap(snapshot.history(for: WatchMetricHistory.sleepID))
        XCTAssertNotNil(sleepHist.currentDisplayValue.range(of: durationPattern, options: .regularExpression))
        XCTAssertLessThan(try snapshot.encodedJSON().count, 32_768)
    }

    func testRawMetricsFromAnotherDayAreIgnored() async {
        let source = MockDataSource(scenario: .normal)
        let raw = await source.fetchRawMetrics(for: referenceDate)
        let history = await source.fetchBaselineHistory(endingAt: calendar.startOfDay(for: referenceDate), days: 30)
        let summary = BiometricPipeline.compute(
            rawMetrics: raw,
            history: history,
            previousDayEndingBattery: nil,
            isMock: true,
            targetSleepMinutes: UserGoals.default.sleepTargetMinutes,
            cachedHistoryDaysCount: 0,
            fetchedHistoryDaysCount: history.count,
            now: referenceDate,
            calendar: calendar
        )
        let otherDay = calendar.date(byAdding: .day, value: -3, to: referenceDate)!
        let otherRaw = await source.fetchRawMetrics(for: otherDay)

        let snapshot = WatchSyncSnapshot.make(
            summary: summary,
            rawMetrics: otherRaw,
            journalEntry: nil,
            hasBiometricData: true,
            themeAccentModeRaw: nil,
            generatedAt: referenceDate,
            calendar: calendar
        )
        XCTAssertNil(snapshot.restingHRBpm, "Vitals de outro dia nunca entram no snapshot do dia")
        XCTAssertNil(snapshot.respiratoryRateBrpm)
        XCTAssertTrue(snapshot.selectedTagIDs.isEmpty)
    }

    // MARK: - Agregação compacta

    func testStressBlocksAggregateInto30MinuteBuckets() {
        let dayStart = calendar.startOfDay(for: referenceDate)
        // 96 blocos de 15 min (2 por bucket) → 48 buckets com média.
        let blocks: [StressBlock] = (0..<96).map { index in
            let start = dayStart.addingTimeInterval(Double(index) * 900)
            return StressBlock(
                id: index,
                startDate: start,
                endDate: start.addingTimeInterval(900),
                value: index.isMultiple(of: 2) ? 20 : 41,
                state: index == 30 ? .workout : .measured,
                avgHeartRateBpm: nil,
                hrvModulationDelta: nil
            )
        }
        let compact = WatchSyncSnapshot.compactStressBlocks(from: blocks, dayStart: dayStart)

        XCTAssertEqual(compact.count, 48)
        XCTAssertEqual(compact.first?.value, 31, "Média de 20 e 41 arredondada")
        XCTAssertTrue(compact[15].isWorkout)
        XCTAssertFalse(compact[14].isWorkout)
        XCTAssertEqual(compact.map(\.index), Array(0..<48))
    }

    func testBatteryTimelineKeepsLastLevelPerBucket() {
        let dayStart = calendar.startOfDay(for: referenceDate)
        let timeline: [BatteryPoint] = (0..<288).map { index in
            BatteryPoint(
                id: index,
                timestamp: dayStart.addingTimeInterval(Double(index) * 300),
                level: 100 - index / 3,
                delta: -0.3
            )
        }
        let compact = WatchSyncSnapshot.compactBatterySeries(from: timeline, dayStart: dayStart)

        XCTAssertEqual(compact.count, 48)
        XCTAssertEqual(compact.first?.level, 100 - 5 / 3, "Último ponto (5º) do primeiro bloco de 30 min")
        XCTAssertTrue(compact.allSatisfy { (5...100).contains($0.level) })
    }

    // MARK: - Check-in e banner

    func testApplyingJournalUpdatesOnlyCheckInFields() {
        let mock = WatchSyncSnapshot.mockSample(for: referenceDate, calendar: calendar)
        let entry = DailyJournalEntry(
            dayKey: mock.dayKey,
            selectedTagIDs: ["alcohol"],
            note: "não vai para o relógio",
            updatedAt: referenceDate.addingTimeInterval(600),
            hooperCheckIn: HooperCheckIn(fatigue: 6)
        )
        let updated = mock.applyingJournal(entry)

        XCTAssertEqual(updated.selectedTagIDs, ["alcohol"])
        XCTAssertEqual(updated.hooperCheckIn?.fatigue, 6)
        XCTAssertEqual(updated.journalUpdatedAt, referenceDate.addingTimeInterval(600))
        XCTAssertEqual(updated.batteryLevel, mock.batteryLevel)
        XCTAssertEqual(updated.compactStressBlocks, mock.compactStressBlocks)

        let cleared = mock.applyingJournal(nil)
        XCTAssertTrue(cleared.selectedTagIDs.isEmpty)
        XCTAssertNil(cleared.hooperCheckIn)
    }

    func testSyncBannerText() {
        let now = referenceDate!
        XCTAssertEqual(WatchSyncStatusFormatter.bannerText(lastSyncedAt: nil, now: now), "Aguardando iPhone")
        XCTAssertEqual(WatchSyncStatusFormatter.bannerText(lastSyncedAt: now.addingTimeInterval(-30), now: now), "Atualizado agora")
        XCTAssertEqual(WatchSyncStatusFormatter.bannerText(lastSyncedAt: now.addingTimeInterval(-18 * 60), now: now), "Atualizado há 18m")
        XCTAssertEqual(WatchSyncStatusFormatter.bannerText(lastSyncedAt: now.addingTimeInterval(-125 * 60), now: now), "Atualizado há 2h 05m")
    }
}
