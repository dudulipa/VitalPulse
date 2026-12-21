import Foundation
import XCTest
@testable import VitalPulse

final class AppPolishTests: XCTestCase {
    private var calendar: Calendar!
    private var referenceDate: Date!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        self.calendar = cal
        self.referenceDate = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12, minute: 0))!
    }

    // MARK: - 1. MockDataSource nos 3 cenários (normal, empty, calibrating)

    func testMockDataSourceScenariosNormalEmptyAndCalibrating() async {
        // Cenário normal
        let normalSource = MockDataSource(scenario: .normal)
        let normalRaw = await normalSource.fetchRawMetrics(for: referenceDate)
        let normalHistory = await normalSource.fetchBaselineHistory(endingAt: referenceDate, days: 90)
        let normalWorkouts = await normalSource.fetchWorkouts(for: .days90, referenceDate: referenceDate).workouts

        XCTAssertGreaterThan(normalRaw.sleepSummary.totalAsleepMinutes, 0)
        XCTAssertFalse(normalRaw.hrvSamples.isEmpty)
        XCTAssertEqual(normalHistory.count, 90)
        XCTAssertEqual(normalWorkouts.count, 7)

        // Cenário empty
        let emptySource = MockDataSource(scenario: .empty)
        let emptyRaw = await emptySource.fetchRawMetrics(for: referenceDate)
        let emptyHistory = await emptySource.fetchBaselineHistory(endingAt: referenceDate, days: 90)
        let emptyWorkouts = await emptySource.fetchWorkouts(for: .all, referenceDate: referenceDate).workouts

        XCTAssertEqual(emptyRaw.sleepSummary.totalAsleepMinutes, 0)
        XCTAssertTrue(emptyRaw.hrvSamples.isEmpty)
        XCTAssertTrue(emptyRaw.heartRateSamples.isEmpty)
        XCTAssertNil(emptyRaw.steps)
        XCTAssertNil(emptyRaw.activeEnergyKcal)
        XCTAssertNil(emptyRaw.restingHeartRateBpm)
        XCTAssertNil(emptyRaw.wristTemperatureCelsius)
        XCTAssertTrue(emptyHistory.isEmpty)
        XCTAssertTrue(emptyWorkouts.isEmpty)

        // Cenário calibrating (apenas 4 dias válidos -> .calibrating(4, 7))
        let calibratingSource = MockDataSource(scenario: .calibrating)
        let calRaw = await calibratingSource.fetchRawMetrics(for: referenceDate)
        let calHistory = await calibratingSource.fetchBaselineHistory(endingAt: referenceDate, days: 30)

        XCTAssertGreaterThan(calRaw.sleepSummary.totalAsleepMinutes, 0)
        XCTAssertEqual(calHistory.count, 4)

        let calSummary = BiometricPipeline.compute(
            rawMetrics: calRaw,
            history: calHistory,
            previousDayEndingBattery: nil,
            isMock: true,
            targetSleepMinutes: UserGoals.default.sleepTargetMinutes,
            cachedHistoryDaysCount: 0,
            fetchedHistoryDaysCount: calHistory.count,
            now: referenceDate,
            calendar: calendar
        )

        XCTAssertEqual(
            calSummary.baselines.calibrationStatus,
            .calibrating(daysCollected: 4, targetDays: 7)
        )
        XCTAssertTrue(calSummary.baselines.calibrationStatus.isCalibrating)
    }

    // MARK: - 2. Zero NaN / Infinity em todos os motores nos cenários empty e calibrating

    func testAllEnginesProduceZeroNaNOrInfinityInEmptyAndCalibratingScenarios() async {
        for scenario in [MockDataScenario.empty, .calibrating] {
            let source = MockDataSource(scenario: scenario)
            let raw = await source.fetchRawMetrics(for: referenceDate)
            let history = await source.fetchBaselineHistory(endingAt: referenceDate, days: 90)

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

            // Fatigue
            XCTAssertTrue(summary.fatigue.dailyLoad.isFinite)
            XCTAssertTrue(summary.fatigue.atl7d.isFinite)
            XCTAssertTrue(summary.fatigue.ctl28d.isFinite)
            if let acwr = summary.fatigue.acwr {
                XCTAssertTrue(acwr.isFinite)
            }

            // BodyBattery & Timeline
            XCTAssertGreaterThanOrEqual(summary.bodyBattery.left, 0)
            XCTAssertLessThanOrEqual(summary.bodyBattery.left, 100)
            let timeline = ChartSeriesBuilder.buildTimeline(summary: summary, rawMetrics: raw, calendar: calendar)
            for pt in timeline.points {
                XCTAssertTrue(pt.hourOfDay.isFinite)
                XCTAssertGreaterThanOrEqual(pt.batteryValue, 0)
                XCTAssertLessThanOrEqual(pt.batteryValue, 100)
            }

            // Stress
            let stressSeries = ChartSeriesBuilder.buildStress(stress: summary.stress, rawMetrics: raw, calendar: calendar)
            for seg in stressSeries.segments {
                for pt in seg.points {
                    XCTAssertTrue(pt.value.isFinite)
                    XCTAssertTrue(pt.hourOfDay.isFinite)
                }
            }

            // ActivityEngine com lista vazia
            let emptyZones = ActivityEngine.computeHeartRateZones(
                samples: [],
                workoutStart: referenceDate,
                workoutEnd: referenceDate.addingTimeInterval(1800),
                maxHeartRateBpm: UserGoals.default.maxHeartRateBpm
            )
            XCTAssertEqual(emptyZones.count, 5)
            for slice in emptyZones {
                XCTAssertTrue(slice.durationSeconds.isFinite)
                XCTAssertTrue(slice.percentage.isFinite)
            }

            // HistoryEngine em todas as métricas principais e nas 3 janelas
            let allMetrics: [HistoryMetricKind] = [
                .bodyBatteryLeft,
                .bodyBatteryCharged,
                .bodyBatteryDrained,
                .sleepDuration,
                .fatigueATL,
                .hrvSdnn,
                .sleepHeartRate,
                .respiratoryRate,
                .wristTemperature,
                .steps,
                .activeEnergy,
                .workoutDuration,
                .habitTag(id: "hydration_ok", title: "Hidratação em dia"),
                .stressDailyAverage,
                .stressDailyPeak,
                .stressDailyLowest,
                .workoutCount,
                .workoutActiveCalories
            ]

            for metric in allMetrics {
                for range in HistoryRange.allCases {
                    let series = HistoryEngine.buildSeries(
                        metric: metric,
                        range: range,
                        referenceDate: referenceDate,
                        baselineHistory: history,
                        dailySummaries: [summary.dayKey: summary],
                        journalEntries: [:],
                        goals: .default,
                        baselines: summary.baselines,
                        calendar: calendar
                    )

                    XCTAssertEqual(series.points.count, range.rawValue)
                    if let avg = series.stats.average { XCTAssertTrue(avg.isFinite) }
                    if let minV = series.stats.min { XCTAssertTrue(minV.isFinite) }
                    if let maxV = series.stats.max { XCTAssertTrue(maxV.isFinite) }
                    for pt in series.points {
                        if let v = pt.value { XCTAssertTrue(v.isFinite) }
                    }
                }
            }
        }
    }
}
