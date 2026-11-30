import Foundation
import XCTest
@testable import VitalPulse

final class ChartSeriesBuilderTests: XCTestCase {
    private var calendar: Calendar!
    private var fixedDay: Date!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        self.calendar = cal
        self.fixedDay = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 0, minute: 0, second: 0))!
    }

    private func makeRawMetrics(
        bedStart: Date? = nil,
        wakeEnd: Date? = nil,
        workouts: [RawWorkoutSummary] = []
    ) -> RawDayMetrics {
        let sleepMins: Int
        if let s = bedStart, let e = wakeEnd {
            sleepMins = max(0, Int((e.timeIntervalSince(s) / 60.0).rounded()))
        } else {
            sleepMins = 0
        }

        return RawDayMetrics(
            date: fixedDay,
            steps: 7000,
            activeEnergyKcal: 450,
            basalEnergyKcal: 1700,
            restingHeartRateBpm: 55,
            heartRateSummary: .empty,
            heartRateSamples: [],
            sleepHeartRateAvgBpm: 51,
            hrvSamples: [
                TimedMetricSample(value: 64, date: fixedDay.addingTimeInterval(5 * 3600), sourceName: "Watch")
            ],
            sleepSummary: RawSleepSummary(
                totalAsleepMinutes: sleepMins,
                remMinutes: sleepMins / 4,
                coreMinutes: sleepMins / 2,
                deepMinutes: sleepMins / 4,
                unspecifiedMinutes: 0,
                awakeMinutes: 10,
                inBedMinutes: sleepMins + 10,
                bedtimeStart: bedStart,
                wakeTimeEnd: wakeEnd,
                selectedSourceDescription: sleepMins > 0 ? "Apple Watch (prioritário)" : "Sem registros na janela",
                rawSampleCount: sleepMins > 0 ? 12 : 0
            ),
            respiratoryRateSummary: .empty,
            wristTemperatureCelsius: nil,
            wristTemperatureDate: nil,
            heartRateRecoveryBpm: nil,
            heartRateRecoveryDate: nil,
            workouts: workouts,
            recentWorkouts: workouts,
            metricErrors: [:],
            fetchedAt: fixedDay.addingTimeInterval(22 * 3600)
        )
    }

    private func makeBlock(index: Int, state: StressBlockState, value: Int?, hr: Double? = nil) -> StressBlock {
        let start = fixedDay.addingTimeInterval(Double(index) * 1800.0)
        let end = start.addingTimeInterval(1800.0)
        return StressBlock(
            id: index,
            startDate: start,
            endDate: end,
            value: value,
            state: state,
            avgHeartRateBpm: hr,
            hrvModulationDelta: nil
        )
    }

    // MARK: - 1. Lacuna .noData gera 2 segmentos distintos e 1 noDataBand

    func testStressSeriesSplitsSegmentsAcrossNoDataGap() {
        let blocks: [StressBlock] = [
            makeBlock(index: 10, state: .measured, value: 25, hr: 65),
            makeBlock(index: 11, state: .measured, value: 32, hr: 68),
            makeBlock(index: 12, state: .noData, value: nil),
            makeBlock(index: 13, state: .noData, value: nil),
            makeBlock(index: 14, state: .noData, value: nil),
            makeBlock(index: 15, state: .measured, value: 48, hr: 75),
            makeBlock(index: 16, state: .measured, value: 40, hr: 71)
        ]

        let stressResult = StressDayResult(
            blocks: blocks,
            lowest: 25,
            current: 40,
            highest: 48,
            average: 36,
            measuredBlockCount: 4,
            interpolatedBlockCount: 0,
            workoutBlockCount: 0,
            noDataBlockCount: 3,
            hrvSamplesUsedCount: 1,
            inputsBreakdown: []
        )

        let series = ChartSeriesBuilder.buildStress(
            stress: stressResult,
            rawMetrics: makeRawMetrics(),
            calendar: calendar
        )

        XCTAssertEqual(series.segments.count, 2, "Lacuna .noData deve quebrar a linha em exatamente 2 segmentos")
        XCTAssertNotEqual(series.segments[0].segmentID, series.segments[1].segmentID)
        XCTAssertEqual(series.segments[0].points.map(\.id), [10, 11])
        XCTAssertEqual(series.segments[1].points.map(\.id), [15, 16])

        XCTAssertEqual(series.noDataBands.count, 1)
        XCTAssertEqual(series.noDataBands[0].startHour, 6.0, accuracy: 0.001)
        XCTAssertEqual(series.noDataBands[0].endHour, 7.5, accuracy: 0.001)
        XCTAssertEqual(series.noDataBands[0].durationMinutes, 90)
    }

    // MARK: - 2. Bloco .workout separa segmentos e aparece em workoutBands

    func testStressSeriesSplitsSegmentsAcrossWorkoutAndRecordsBand() {
        let runWorkout = RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: fixedDay.addingTimeInterval(7.5 * 3600),
            endDate: fixedDay.addingTimeInterval(8.5 * 3600),
            durationSeconds: 3600,
            activeEnergyKcal: 450,
            distanceMeters: 8000,
            avgHeartRateBpm: 150,
            maxHeartRateBpm: 170,
            hasGPSRoute: true,
            routePointCount: 120,
            routePoints: [],
            sourceName: "Watch"
        )

        let blocks: [StressBlock] = [
            makeBlock(index: 13, state: .measured, value: 20, hr: 60),
            makeBlock(index: 14, state: .measured, value: 24, hr: 62),
            makeBlock(index: 15, state: .workout, value: nil),
            makeBlock(index: 16, state: .workout, value: nil),
            makeBlock(index: 17, state: .measured, value: 52, hr: 78)
        ]

        let stressResult = StressDayResult(
            blocks: blocks,
            lowest: 20,
            current: 52,
            highest: 52,
            average: 32,
            measuredBlockCount: 3,
            interpolatedBlockCount: 0,
            workoutBlockCount: 2,
            noDataBlockCount: 0,
            hrvSamplesUsedCount: 0,
            inputsBreakdown: []
        )

        let series = ChartSeriesBuilder.buildStress(
            stress: stressResult,
            rawMetrics: makeRawMetrics(workouts: [runWorkout]),
            calendar: calendar
        )

        XCTAssertEqual(series.segments.count, 2)
        XCTAssertEqual(series.workoutBands.count, 1)
        XCTAssertEqual(series.workoutBands[0].label, "Corrida")
        XCTAssertEqual(series.workoutBands[0].startHour, 7.5, accuracy: 0.001)
        XCTAssertEqual(series.workoutBands[0].endHour, 8.5, accuracy: 0.001)
    }

    // MARK: - 3. Bloco .interpolated preservado com isInterpolated == true

    func testStressSeriesPreservesInterpolatedBlocks() {
        let blocks: [StressBlock] = [
            makeBlock(index: 20, state: .measured, value: 30, hr: 66),
            makeBlock(index: 21, state: .interpolated, value: 40, hr: nil),
            makeBlock(index: 22, state: .measured, value: 50, hr: 76)
        ]

        let stressResult = StressDayResult(
            blocks: blocks,
            lowest: 30,
            current: 50,
            highest: 50,
            average: 40,
            measuredBlockCount: 2,
            interpolatedBlockCount: 1,
            workoutBlockCount: 0,
            noDataBlockCount: 0,
            hrvSamplesUsedCount: 0,
            inputsBreakdown: []
        )

        let series = ChartSeriesBuilder.buildStress(
            stress: stressResult,
            rawMetrics: makeRawMetrics(),
            calendar: calendar
        )

        let interpolatedSegments = series.segments.filter(\.isInterpolated)
        XCTAssertEqual(interpolatedSegments.count, 1)
        let interpPoint = interpolatedSegments[0].points.first { $0.id == 21 }
        XCTAssertNotNil(interpPoint)
        XCTAssertTrue(interpPoint?.isInterpolated ?? false)
        XCTAssertEqual(interpPoint?.value, 40.0)
    }

    // MARK: - 4. TimelineSeriesBuilder ordenação, pico/mínimo e sleepWindowHours

    func testTimelineSeriesOrderingPeakTroughAndSleepWindow() {
        let bedStart = fixedDay.addingTimeInterval(-1.0 * 3600) // 23:00 do dia anterior -> clampeia para 0.0h hoje
        let wakeEnd = fixedDay.addingTimeInterval(6.5 * 3600)   // 06:30 de hoje -> 6.5h
        let raw = makeRawMetrics(bedStart: bedStart, wakeEnd: wakeEnd)

        let points: [BatteryPoint] = [
            BatteryPoint(id: 20, timestamp: fixedDay.addingTimeInterval(10 * 3600), level: 74, delta: -2),
            BatteryPoint(id: 0, timestamp: fixedDay, level: 42, delta: 0),
            BatteryPoint(id: 13, timestamp: fixedDay.addingTimeInterval(6.5 * 3600), level: 92, delta: 4),
            BatteryPoint(id: 36, timestamp: fixedDay.addingTimeInterval(18 * 3600), level: 31, delta: -3)
        ]

        let summary = ComputedDaySummary(
            dayKey: DayKey.string(for: fixedDay, calendar: calendar),
            date: fixedDay,
            isMock: true,
            baselines: BaselineEngine.compute(rawMetrics: raw, todayDailyLoad: 20, history: [], calendar: calendar),
            sleepScore: SleepScoreResult(
                score: 88, durationScore: 95, architectureScore: 85, efficiencyScore: 90, recoveryScore: 80,
                targetSleepMinutes: 480, totalAsleepMinutes: 450, statusLabel: "Excelente", inputsBreakdown: []
            ),
            fatigue: FatigueResult(dailyLoad: 20, atl7d: 25, ctl28d: 30, acwr: 0.83, level: .moderate, inputsBreakdown: []),
            stress: StressDayResult(
                blocks: [], lowest: nil, current: nil, highest: nil, average: nil,
                measuredBlockCount: 0, interpolatedBlockCount: 0, workoutBlockCount: 0, noDataBlockCount: 0,
                hrvSamplesUsedCount: 0, inputsBreakdown: []
            ),
            bodyBattery: BodyBatteryResult(
                startLevel: 42, charged: 50, drained: 61, left: 31, timeline: points, inputsBreakdown: []
            ),
            computedAt: fixedDay,
            cachedHistoryDaysCount: 0,
            fetchedHistoryDaysCount: 0
        )

        let timeline = ChartSeriesBuilder.buildTimeline(summary: summary, rawMetrics: raw, calendar: calendar)

        // Ordenado por hourOfDay em [0, 24]
        XCTAssertEqual(timeline.points.map(\.id), [0, 13, 20, 36])
        for i in 1..<timeline.points.count {
            XCTAssertLessThanOrEqual(timeline.points[i - 1].hourOfDay, timeline.points[i].hourOfDay)
        }
        XCTAssertTrue(timeline.points.allSatisfy { $0.hourOfDay >= 0.0 && $0.hourOfDay <= 24.0 })

        // Pico e mínimo
        XCTAssertEqual(timeline.peakValue, 92)
        XCTAssertEqual(timeline.peakTime, fixedDay.addingTimeInterval(6.5 * 3600))
        XCTAssertEqual(timeline.troughValue, 31)
        XCTAssertEqual(timeline.troughTime, fixedDay.addingTimeInterval(18 * 3600))

        // Janela de sono clampeada ao dia selecionado [0.0, 6.5]
        XCTAssertEqual(timeline.sleepWindowHours?.lowerBound ?? -1, 0.0, accuracy: 0.001)
        XCTAssertEqual(timeline.sleepWindowHours?.upperBound ?? -1, 6.5, accuracy: 0.001)
    }

    // MARK: - 5. Dia completamente vazio sem crash nem NaN

    func testEmptyDayProducesEmptySeriesWithoutNaN() {
        let raw = makeRawMetrics()
        let emptyStress = StressDayResult(
            blocks: [],
            lowest: nil,
            current: nil,
            highest: nil,
            average: nil,
            measuredBlockCount: 0,
            interpolatedBlockCount: 0,
            workoutBlockCount: 0,
            noDataBlockCount: 0,
            hrvSamplesUsedCount: 0,
            inputsBreakdown: []
        )

        let stressSeries = ChartSeriesBuilder.buildStress(stress: emptyStress, rawMetrics: raw, calendar: calendar)
        XCTAssertTrue(stressSeries.segments.isEmpty)
        XCTAssertTrue(stressSeries.noDataBands.isEmpty)
        XCTAssertTrue(stressSeries.workoutBands.isEmpty)
        XCTAssertNil(stressSeries.slot(forHour: 12.0))

        let emptySummary = ComputedDaySummary(
            dayKey: DayKey.string(for: fixedDay, calendar: calendar),
            date: fixedDay,
            isMock: false,
            baselines: BaselineEngine.compute(rawMetrics: raw, todayDailyLoad: 0, history: [], calendar: calendar),
            sleepScore: SleepScoreResult(
                score: nil, durationScore: nil, architectureScore: nil, efficiencyScore: nil, recoveryScore: nil,
                targetSleepMinutes: 480, totalAsleepMinutes: 0, statusLabel: "Sem dados de sono", inputsBreakdown: []
            ),
            fatigue: FatigueResult(dailyLoad: 0, atl7d: 0, ctl28d: 0, acwr: nil, level: .light, inputsBreakdown: []),
            stress: emptyStress,
            bodyBattery: BodyBatteryResult(startLevel: 50, charged: 0, drained: 0, left: 50, timeline: [], inputsBreakdown: []),
            computedAt: fixedDay,
            cachedHistoryDaysCount: 0,
            fetchedHistoryDaysCount: 0
        )

        let timelineSeries = ChartSeriesBuilder.buildTimeline(summary: emptySummary, rawMetrics: raw, calendar: calendar)
        XCTAssertTrue(timelineSeries.points.isEmpty)
        XCTAssertNil(timelineSeries.peakValue)
        XCTAssertNil(timelineSeries.troughValue)
        XCTAssertNil(timelineSeries.sleepWindowHours)
        XCTAssertNil(timelineSeries.nearestPoint(toHour: 12.0))
    }
}
