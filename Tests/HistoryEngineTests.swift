import Foundation
import XCTest
@testable import VitalPulse

final class HistoryEngineTests: XCTestCase {
    private var calendar: Calendar!
    private var referenceDate: Date!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        self.calendar = cal
        self.referenceDate = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12, minute: 0))!
    }

    // MARK: - 1. DurationFormatter ("Xh YYm")

    func testDurationFormatterStandardOutputs() {
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: 0), "0h 00m")
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: 45), "0h 45m")
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: 60), "1h 00m")
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: 485), "8h 05m")
        XCTAssertEqual(DurationFormatter.formatHoursMinutes(totalMinutes: -15), "0h 00m")
        XCTAssertEqual(RawSleepSummary.formatDuration(minutes: 428), "7h 08m")
    }

    // MARK: - 2. Janelas de 7, 30 e 90 dias em ordem cronológica terminando em referenceDate

    func testSevenThirtyAndNinetyDayWindowsChronologicalOrder() {
        let endStart = calendar.startOfDay(for: referenceDate)
        let samples = (0..<95).map { offset -> DailyBaselineSample in
            let date = calendar.date(byAdding: .day, value: -offset, to: endStart)!
            return makeBaselineSample(date: date, sleepMinutes: 450 + (offset % 30), hrvMs: 60.0 + Double(offset % 10))
        }

        for range in [HistoryRange.days7, .days30, .days90] {
            let series = HistoryEngine.buildSeries(
                metric: .sleepDuration,
                range: range,
                referenceDate: referenceDate,
                baselineHistory: samples,
                dailySummaries: [:],
                journalEntries: [:],
                goals: .default,
                baselines: nil,
                calendar: calendar
            )

            XCTAssertEqual(series.points.count, range.rawValue)
            XCTAssertEqual(series.points.last?.date, endStart)

            let expectedFirst = calendar.date(byAdding: .day, value: -(range.rawValue - 1), to: endStart)!
            XCTAssertEqual(series.points.first?.date, expectedFirst)

            for idx in 1..<series.points.count {
                XCTAssertLessThan(series.points[idx - 1].date, series.points[idx].date)
            }
        }
    }

    // MARK: - 3. Preservação de lacunas (nil) em VFC (SDNN) sem zeros falsos

    func testHRVGapsRemainNilAndDoNotDistortStats() {
        let endStart = calendar.startOfDay(for: referenceDate)
        // 7 dias: dias -6, -5, -4 com valores 50, 60, 70; dias -3 e -2 SEM LEITURA (nil); dias -1 e 0 com 80, 90
        let hrvByOffset: [Int: Double?] = [
            6: 50.0,
            5: 60.0,
            4: 70.0,
            3: nil,
            2: nil,
            1: 80.0,
            0: 90.0
        ]

        let samples = hrvByOffset.map { offset, hrv -> DailyBaselineSample in
            let date = calendar.date(byAdding: .day, value: -offset, to: endStart)!
            return makeBaselineSample(date: date, sleepMinutes: 480, hrvMs: hrv)
        }

        let series = HistoryEngine.buildSeries(
            metric: .hrvSdnn,
            range: .days7,
            referenceDate: referenceDate,
            baselineHistory: samples,
            dailySummaries: [:],
            journalEntries: [:],
            goals: .default,
            baselines: nil,
            calendar: calendar
        )

        XCTAssertEqual(series.metric.title, "VFC (SDNN)")
        XCTAssertEqual(series.stats.validDaysCount, 5)
        XCTAssertEqual(series.stats.totalDaysCount, 7)

        // Média exata dos 5 dias válidos: (50+60+70+80+90)/5 = 70.0 (se nil virasse 0 seria 50.0!)
        XCTAssertEqual(series.stats.average ?? 0, 70.0, accuracy: 0.01)
        // Mínimo exato = 50.0 (NUNCA 0!)
        XCTAssertEqual(series.stats.min ?? 0, 50.0, accuracy: 0.01)
        XCTAssertEqual(series.stats.max ?? 0, 90.0, accuracy: 0.01)

        // Dias sem leitura devem ter value == nil e formattedValue == "Sem dados"
        let missingPoints = series.points.filter { $0.value == nil }
        XCTAssertEqual(missingPoints.count, 2)
        for missing in missingPoints {
            XCTAssertEqual(missing.formattedValue, "Sem dados")
        }

        // Segmentação de linha deve quebrar nos 2 dias ausentes -> 2 segmentos (3 pontos e 2 pontos)
        let segments = HistoryEngine.lineSegments(from: series.points)
        XCTAssertEqual(segments.count, 2)
        XCTAssertEqual(segments[0].count, 3)
        XCTAssertEqual(segments[1].count, 2)
    }

    // MARK: - 4. Tendência e segurança em histórico 100% vazio (zero crashes, zero NaN)

    func testTrendCalculationAndEmptyHistorySafety() {
        let endStart = calendar.startOfDay(for: referenceDate)

        // Histórico 100% vazio
        let emptySeries = HistoryEngine.buildSeries(
            metric: .sleepDuration,
            range: .days30,
            referenceDate: referenceDate,
            baselineHistory: [],
            dailySummaries: [:],
            journalEntries: [:],
            goals: .default,
            baselines: nil,
            calendar: calendar
        )

        XCTAssertEqual(emptySeries.points.count, 30)
        XCTAssertEqual(emptySeries.stats.validDaysCount, 0)
        XCTAssertNil(emptySeries.stats.average)
        XCTAssertNil(emptySeries.stats.min)
        XCTAssertNil(emptySeries.stats.max)
        XCTAssertNil(emptySeries.stats.trendDeltaText)
        XCTAssertEqual(emptySeries.stats.formattedAverage, "--")
        XCTAssertEqual(emptySeries.stats.formattedMin, "--")
        XCTAssertEqual(emptySeries.stats.formattedMax, "--")
        XCTAssertEqual(emptySeries.stats.formattedLatest, "--")

        // Tendência positiva clara: primeiros 4 dias = 400 min, últimos 4 dias = 480 min (+20%)
        let risingSamples: [DailyBaselineSample] = (0..<8).map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: endStart)!
            let sleepMin = offset < 4 ? 480 : 400
            return makeBaselineSample(date: date, sleepMinutes: sleepMin, hrvMs: 65.0)
        }
        let risingSeries = HistoryEngine.buildSeries(
            metric: .sleepDuration,
            range: .days7,
            referenceDate: referenceDate,
            baselineHistory: risingSamples,
            dailySummaries: [:],
            journalEntries: [:],
            goals: .default,
            baselines: nil,
            calendar: calendar
        )
        XCTAssertNotNil(risingSeries.stats.trendDeltaText)
        XCTAssertTrue(risingSeries.stats.trendDeltaText?.hasPrefix("+") == true)
        XCTAssertEqual(risingSeries.stats.formattedMax, "8h 00m")
        XCTAssertEqual(risingSeries.stats.formattedMin, "6h 40m")
    }

    // MARK: - 5. Histórico de habitTag lendo marcações reais do JournalStore (7, 30 e 90 dias)

    func testHabitTagHistoryFromJournalStore() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseHistoryHabitTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = JournalStore(baseURL: tempDir)
        let endStart = calendar.startOfDay(for: referenceDate)

        // Marca "hydration_ok":
        // - 3 dias dentro dos últimos 7 dias (offsets 0, 2, 5)
        // - +2 dias entre 8 e 30 dias (offsets 12, 24) -> total 5 em 30d
        // - +3 dias entre 31 e 90 dias (offsets 40, 60, 80) -> total 8 em 90d
        for offset in [0, 2, 5, 12, 24, 40, 60, 80] {
            let d = calendar.date(byAdding: .day, value: -offset, to: endStart)!
            let key = DayKey.string(for: d, calendar: calendar)
            store.toggleTag("hydration_ok", for: key, now: d)
        }

        let metric = HistoryMetricKind.habitTag(id: "hydration_ok", title: "Hidratação em dia")

        let s7 = HistoryEngine.buildSeries(
            metric: metric,
            range: .days7,
            referenceDate: referenceDate,
            baselineHistory: [],
            dailySummaries: [:],
            journalEntries: store.entries,
            goals: .default,
            baselines: nil,
            calendar: calendar
        )
        let s30 = HistoryEngine.buildSeries(
            metric: metric,
            range: .days30,
            referenceDate: referenceDate,
            baselineHistory: [],
            dailySummaries: [:],
            journalEntries: store.entries,
            goals: .default,
            baselines: nil,
            calendar: calendar
        )
        let s90 = HistoryEngine.buildSeries(
            metric: metric,
            range: .days90,
            referenceDate: referenceDate,
            baselineHistory: [],
            dailySummaries: [:],
            journalEntries: store.entries,
            goals: .default,
            baselines: nil,
            calendar: calendar
        )

        XCTAssertEqual(s7.points.count, 7)
        XCTAssertEqual(s7.stats.validDaysCount, 3)

        XCTAssertEqual(s30.points.count, 30)
        XCTAssertEqual(s30.stats.validDaysCount, 5)

        XCTAssertEqual(s90.points.count, 90)
        XCTAssertEqual(s90.stats.validDaysCount, 8)
        XCTAssertEqual(s90.stats.formattedLatest, "Marcada")
    }

    // MARK: - Helpers

    private func makeBaselineSample(
        date: Date,
        sleepMinutes: Int,
        hrvMs: Double?
    ) -> DailyBaselineSample {
        DailyBaselineSample(
            dayKey: DayKey.string(for: date, calendar: calendar),
            date: date,
            totalSleepMinutes: sleepMinutes,
            remMinutes: sleepMinutes / 5,
            deepMinutes: sleepMinutes / 6,
            restingHeartRateBpm: 54.0,
            sleepHeartRateAvgBpm: 51.0,
            hrvSdnAvgMs: hrvMs,
            respiratoryRateAvg: 14.2,
            wristTemperatureCelsius: 36.42,
            activeEnergyKcal: 520.0,
            dailyTrainingLoad: 45.0,
            steps: 8500,
            workoutMinutes: 45,
            workoutCount: 1,
            workoutActiveCaloriesKcal: 380.0
        )
    }
}
