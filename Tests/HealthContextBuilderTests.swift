import XCTest
@testable import VitalPulse

final class HealthContextBuilderTests: XCTestCase {

    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return cal
    }

    // MARK: - Escolha da janela

    func testScopeDefaultsToWeek() {
        XCTAssertEqual(HealthContextBuilder.scope(for: "Como foi meu sono?"), .week)
        XCTAssertEqual(HealthContextBuilder.scope(for: "Estou pronto pra treinar hoje?"), .week)
        XCTAssertEqual(HealthContextBuilder.scope(for: "Fiz o mesmo treino de ontem?"), .week)
    }

    func testScopeDetectsMonth() {
        XCTAssertEqual(HealthContextBuilder.scope(for: "Como meu HRV evoluiu no último mês?"), .month)
        XCTAssertEqual(HealthContextBuilder.scope(for: "media dos ultimos 30 dias"), .month)
        XCTAssertEqual(HealthContextBuilder.scope(for: "e nas últimas semanas?"), .month)
    }

    func testScopeDetectsQuarter() {
        XCTAssertEqual(HealthContextBuilder.scope(for: "Compare os últimos 3 meses"), .quarter)
        XCTAssertEqual(HealthContextBuilder.scope(for: "Resumo dos últimos 90 dias"), .quarter)
        XCTAssertEqual(HealthContextBuilder.scope(for: "Como foi o trimestre?"), .quarter)
    }

    // MARK: - Montagem

    func testBuildWithoutSummaryStillProducesHistoryAndJournal() {
        let reference = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!
        let history = (1...10).reversed().map { offset in
            makeSample(daysBefore: offset, from: reference, sleep: 420 + offset, hrv: 50 + Double(offset))
        }
        let lastKey = history.last!.dayKey
        let journal = [
            lastKey: DailyJournalEntry(dayKey: lastKey, selectedTagIDs: ["alcohol"], note: "Festa")
        ]

        let snapshot = AssistantDataSnapshot(
            referenceDate: reference,
            isToday: true,
            isMock: true,
            todaySummary: nil,
            todayRaw: nil,
            readiness: nil,
            history: history,
            journalEntries: journal,
            goals: .default,
            workouts: []
        )

        let text = HealthContextBuilder.build(snapshot: snapshot, scope: .week, calendar: calendar)

        XCTAssertTrue(text.contains("DATA DE REFERÊNCIA: 2026-12-01 (hoje)"))
        XCTAssertTrue(text.contains("modo de dados simulados"))
        XCTAssertTrue(text.contains("Sem resumo calculado"))
        XCTAssertTrue(text.contains("MÉDIAS DOS ÚLTIMOS 7 DIAS (7 dias com dados)"))
        XCTAssertTrue(text.contains("Álcool"))
        XCTAssertTrue(text.contains("Festa"))
        // Só os 7 dias mais recentes entram na janela semanal.
        XCTAssertFalse(text.contains(history.first!.dayKey))
    }

    func testQuarterScopeGroupsByWeek() {
        let reference = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!
        let history = (1...90).reversed().map { offset in
            makeSample(daysBefore: offset, from: reference, sleep: 450, hrv: 55)
        }
        let snapshot = AssistantDataSnapshot(
            referenceDate: reference,
            isToday: true,
            isMock: false,
            todaySummary: nil,
            todayRaw: nil,
            readiness: nil,
            history: history,
            journalEntries: [:],
            goals: .default,
            workouts: []
        )

        let text = HealthContextBuilder.build(snapshot: snapshot, scope: .quarter, calendar: calendar)
        let weekLines = text.split(separator: "\n").filter { $0.hasPrefix("semana de ") }

        XCTAssertEqual(weekLines.count, 13)
        XCTAssertTrue(text.contains("sono 7h 30m"))
    }

    func testCleanedRemovesThinkingBlocks() {
        XCTAssertEqual(HealthAssistantTextCleaner.clean("<think>\nhmm\n</think>\nOlá!"), "Olá!")
        XCTAssertEqual(HealthAssistantTextCleaner.clean("<think>pensando sem fim"), "")
        XCTAssertEqual(HealthAssistantTextCleaner.clean("Resposta normal"), "Resposta normal")
    }

    // MARK: - Helpers

    private func makeSample(daysBefore offset: Int, from reference: Date, sleep: Int, hrv: Double) -> DailyBaselineSample {
        let date = calendar.date(byAdding: .day, value: -offset, to: reference)!
        return DailyBaselineSample(
            dayKey: DayKey.string(for: date, calendar: calendar),
            date: date,
            totalSleepMinutes: sleep,
            remMinutes: 90,
            deepMinutes: 60,
            restingHeartRateBpm: 55,
            sleepHeartRateAvgBpm: 52,
            hrvSdnAvgMs: hrv,
            respiratoryRateAvg: 14,
            wristTemperatureCelsius: nil,
            activeEnergyKcal: 500,
            dailyTrainingLoad: 80,
            steps: 9000,
            workoutMinutes: 45,
            workoutCount: 1,
            bodyBatteryLeft: 60,
            stressAverage: 30
        )
    }
}
