import Foundation
import XCTest
@testable import VitalPulse

final class StressAnalyticsAndReadinessTests: XCTestCase {
    private var calendar: Calendar!
    private var referenceDate: Date!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        self.calendar = cal
        self.referenceDate = cal.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 15, minute: 0))!
    }

    // MARK: - 1. Mood Classification ("Bonequinhos")

    func testStressMoodClassificationAllBandsAndNil() {
        XCTAssertNil(StressAnalyticsEngine.moodLevel(for: nil))
        XCTAssertEqual(StressAnalyticsEngine.moodLevel(for: 0), .great)
        XCTAssertEqual(StressAnalyticsEngine.moodLevel(for: 25), .great)
        XCTAssertEqual(StressAnalyticsEngine.moodLevel(for: 26), .normal)
        XCTAssertEqual(StressAnalyticsEngine.moodLevel(for: 50), .normal)
        XCTAssertEqual(StressAnalyticsEngine.moodLevel(for: 51), .payAttention)
        XCTAssertEqual(StressAnalyticsEngine.moodLevel(for: 75), .payAttention)
        XCTAssertEqual(StressAnalyticsEngine.moodLevel(for: 76), .overload)
        XCTAssertEqual(StressAnalyticsEngine.moodLevel(for: 100), .overload)
    }

    // MARK: - 2. Matriz 7 Dias e 4 Semanas (7x12, células futuras e contagem de períodos)

    func testStressPatternMatrixSevenDaysAndFourWeeks() async {
        let source = MockDataSource(scenario: .normal)
        let raw = await source.fetchRawMetrics(for: referenceDate)
        let history = await source.fetchBaselineHistory(endingAt: referenceDate, days: 30)

        let summary = BiometricPipeline.compute(
            rawMetrics: raw,
            history: history,
            previousDayEndingBattery: 65,
            isMock: true,
            targetSleepMinutes: 480,
            cachedHistoryDaysCount: 0,
            fetchedHistoryDaysCount: history.count,
            now: referenceDate,
            calendar: calendar
        )

        // Resumos reais (mesmo StressEngine) de 10 dias: a matriz só usa blocos medidos, nunca a média diária.
        var summaries: [String: ComputedDaySummary] = [summary.dayKey: summary]
        for offset in 1...9 {
            let date = calendar.date(byAdding: .day, value: -offset, to: referenceDate)!
            let dayRaw = await source.fetchRawMetrics(for: date)
            let daySummary = BiometricPipeline.compute(
                rawMetrics: dayRaw,
                history: history,
                previousDayEndingBattery: 60,
                isMock: true,
                targetSleepMinutes: 480,
                cachedHistoryDaysCount: 0,
                fetchedHistoryDaysCount: history.count,
                now: referenceDate,
                calendar: calendar
            )
            summaries[daySummary.dayKey] = daySummary
        }

        // 7 Dias
        let pattern7d = StressAnalyticsEngine.buildPatternSummary(
            range: .days7,
            referenceDate: referenceDate,
            todayStress: summary.stress,
            baselineHistory: history,
            dailySummaries: summaries,
            now: referenceDate,
            calendar: calendar
        )

        XCTAssertEqual(pattern7d.rows.count, 7)
        for row in pattern7d.rows {
            XCTAssertEqual(row.cells.count, 12)
        }
        // Na última linha (hoje às 15:00), horários 16, 18, 20, 22 devem ser `.future`
        let lastRow = pattern7d.rows.last!
        let futureCells = lastRow.cells.filter { $0.state == .future }
        XCTAssertEqual(futureCells.map(\.hourSlot), [16, 18, 20, 22])

        // Soma das 3 categorias deve bater com totalMeasuredPeriods e percentuais somar ~100%
        let sumPeriods = pattern7d.levelCounts.reduce(0) { $0 + $1.periodCount }
        XCTAssertEqual(sumPeriods, pattern7d.totalMeasuredPeriods)
        XCTAssertGreaterThan(pattern7d.totalMeasuredPeriods, 0)
        let sumPct = pattern7d.levelCounts.reduce(0.0) { $0 + $1.percentage }
        XCTAssertEqual(sumPct, 100.0, accuracy: 0.01)

        // 4 Semanas
        let pattern4w = StressAnalyticsEngine.buildPatternSummary(
            range: .weeks4,
            referenceDate: referenceDate,
            todayStress: summary.stress,
            baselineHistory: history,
            dailySummaries: summaries,
            now: referenceDate,
            calendar: calendar
        )
        XCTAssertEqual(pattern4w.rows.count, 7)
        for row in pattern4w.rows {
            XCTAssertEqual(row.cells.count, 12)
        }
        XCTAssertGreaterThan(pattern4w.totalMeasuredPeriods, pattern7d.totalMeasuredPeriods)

        // Dia sem blocos salvos fica vazio: nada de perfil horário inventado a partir da média diária.
        let onlyToday = StressAnalyticsEngine.buildPatternSummary(
            range: .days7,
            referenceDate: referenceDate,
            todayStress: summary.stress,
            baselineHistory: history,
            dailySummaries: [summary.dayKey: summary],
            now: referenceDate,
            calendar: calendar
        )
        for row in onlyToday.rows.dropLast() {
            XCTAssertTrue(row.cells.allSatisfy { $0.state == .empty }, "Sem blocos medidos → célula vazia, nunca estimada")
        }
    }

    // MARK: - 3. Horários mais estressantes e borda vazia (zero NaN)

    func testMostStressfulHoursRankingAndEmptyFallback() {
        let top = StressAnalyticsEngine.computeMostStressfulHours(
            highCountByHour: [14: 5, 16: 4, 18: 3, 10: 1, 20: 0]
        )
        XCTAssertEqual(top, [14, 16, 18])
        XCTAssertEqual(StressAnalyticsEngine.computeMostStressfulHours(highCountByHour: [0: 1, 14: 2]), [14], "Uma vez só não é recorrente")

        // Sem dados
        let emptyPattern = StressAnalyticsEngine.buildPatternSummary(
            range: .days7,
            referenceDate: referenceDate,
            todayStress: nil,
            baselineHistory: [],
            dailySummaries: [:],
            now: referenceDate,
            calendar: calendar
        )
        XCTAssertEqual(emptyPattern.rows.count, 7)
        XCTAssertEqual(emptyPattern.totalMeasuredPeriods, 0)
        XCTAssertTrue(emptyPattern.mostStressfulHours.isEmpty)
        XCTAssertFalse(emptyPattern.insightMessage.isEmpty)
        for count in emptyPattern.levelCounts {
            XCTAssertEqual(count.periodCount, 0)
            XCTAssertEqual(count.percentage, 0.0)
            XCTAssertFalse(count.percentage.isNaN)
        }
    }

    // MARK: - 4. ReadinessEngine: faixas de status, decomposição e dados vazios

    func testReadinessEngineStatusBandsBreakdownAndEmptySafety() async {
        XCTAssertEqual(ReadinessEngine.status(for: 92), .ready)
        XCTAssertEqual(ReadinessEngine.status(for: 80), .ready)
        XCTAssertEqual(ReadinessEngine.status(for: 79), .moderate)
        XCTAssertEqual(ReadinessEngine.status(for: 55), .moderate)
        XCTAssertEqual(ReadinessEngine.status(for: 54), .recover)
        XCTAssertEqual(ReadinessEngine.status(for: 0), .recover)
        XCTAssertEqual(ReadinessEngine.status(for: nil), .recover)

        let source = MockDataSource(scenario: .normal)
        let raw = await source.fetchRawMetrics(for: referenceDate)
        let history = await source.fetchBaselineHistory(endingAt: referenceDate, days: 30)
        let summary = BiometricPipeline.compute(
            rawMetrics: raw,
            history: history,
            previousDayEndingBattery: 72,
            isMock: true,
            targetSleepMinutes: 480,
            cachedHistoryDaysCount: 0,
            fetchedHistoryDaysCount: history.count,
            now: referenceDate,
            calendar: calendar
        )

        let breakdown = ReadinessEngine.buildBreakdown(
            summary: summary,
            rawMetrics: raw,
            hasBiometricData: true
        )
        XCTAssertEqual(breakdown.score, summary.bodyBattery.left)
        XCTAssertEqual(breakdown.components.count, 4)
        XCTAssertTrue(breakdown.components.contains(where: { $0.title == "VFC (SDNN)" }))
        XCTAssertEqual(breakdown.batteryCharged, summary.bodyBattery.charged)
        XCTAssertEqual(breakdown.batteryDrained, summary.bodyBattery.drained)
        XCTAssertEqual(breakdown.batteryLeft, summary.bodyBattery.left)

        let emptyBreakdown = ReadinessEngine.buildBreakdown(
            summary: nil,
            rawMetrics: nil,
            hasBiometricData: false
        )
        XCTAssertNil(emptyBreakdown.score)
        XCTAssertEqual(emptyBreakdown.status, .recover)
        XCTAssertTrue(emptyBreakdown.components.isEmpty)
    }
}
