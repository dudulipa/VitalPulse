import Foundation
import UIKit
import XCTest
@testable import VitalPulse

final class ActivityCoachSummaryTests: XCTestCase {

    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Sao_Paulo") ?? .current
        return cal
    }

    /// 10 dez 2026, 20:00 (horário de Brasília).
    private var referenceDate: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 20)) ?? Date()
    }

    private func workout(
        daysAgo: Int,
        minutes: Double,
        name: String = "Musculação",
        code: UInt = 50,
        kcal: Double? = 180,
        hr: Double? = 112
    ) -> RawWorkoutSummary {
        let dayStart = calendar.startOfDay(for: referenceDate)
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: dayStart) ?? dayStart
        let start = calendar.date(bySettingHour: 7, minute: 30, second: 0, of: day) ?? day
        return RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: code,
            activityName: name,
            startDate: start,
            endDate: start.addingTimeInterval(minutes * 60),
            durationSeconds: minutes * 60,
            activeEnergyKcal: kcal,
            distanceMeters: nil,
            avgHeartRateBpm: hr,
            maxHeartRateBpm: nil,
            hasGPSRoute: false,
            routePointCount: 0,
            routePoints: [],
            sourceName: "Teste"
        )
    }

    private func assertDurationFormat(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNotNil(
            text.range(of: #"^\d+h \d{2}m$"#, options: .regularExpression),
            "Duração fora do padrão Xh YYm: \(text)",
            file: file,
            line: line
        )
    }

    // MARK: - 1. Assets do Palco do Coach

    func testCoachStageAssetsExistInCatalog() {
        let appBundle = Bundle(for: AppState.self)
        for name in [ActivityCoachStageView.coachAssetName, ActivityCoachStageView.gymAssetName] {
            let image = UIImage(named: name, in: appBundle, compatibleWith: nil)
                ?? UIImage(named: name, in: .main, compatibleWith: nil)
            XCTAssertNotNil(image, "Asset '\(name)' ausente no Assets.xcassets")
            if let image {
                XCTAssertGreaterThan(image.size.width, 0)
                XCTAssertGreaterThan(image.size.height, 0)
            }
        }
        XCTAssertEqual(ActivityCoachStageView.coachAssetName, "activity_coach_avatar")
        XCTAssertEqual(ActivityCoachStageView.gymAssetName, "activity_gym_bg")

        // Avatar com transparência real (cantos do canvas vazios) e retrato vertical.
        if let coach = UIImage(named: "activity_coach_avatar", in: appBundle, compatibleWith: nil),
           let cg = coach.cgImage {
            XCTAssertGreaterThan(coach.size.height, coach.size.width)
            let alphaInfo = cg.alphaInfo
            XCTAssertTrue(
                [.premultipliedLast, .premultipliedFirst, .last, .first].contains(alphaInfo),
                "Avatar do Coach sem canal alfa"
            )
        }
    }

    // MARK: - 2. Resumo determinístico dos últimos 7 dias

    func testDigestCountsOnlyLastSevenDaysAndFormatsDuration() {
        let workouts = [
            workout(daysAgo: 0, minutes: 91),
            workout(daysAgo: 1, minutes: 95),
            workout(daysAgo: 3, minutes: 88),
            workout(daysAgo: 6, minutes: 95),
            workout(daysAgo: 7, minutes: 60),   // fora da janela (8º dia)
            workout(daysAgo: 12, minutes: 45)   // fora da janela
        ]
        let digest = WeeklyActivityDigest.build(
            workouts: workouts,
            referenceDate: referenceDate,
            status: .active,
            calendar: calendar
        )

        XCTAssertEqual(digest.workoutCount, 4)
        XCTAssertEqual(digest.totalMinutes, 369)
        XCTAssertEqual(digest.formattedDuration, "6h 09m")
        assertDurationFormat(digest.formattedDuration)
        XCTAssertEqual(digest.totalActiveKcal, 720)
        XCTAssertEqual(digest.sportCounts.first?.name, "Musculação")
        XCTAssertEqual(digest.sportCounts.first?.count, 4)
        XCTAssertEqual(digest.averageHeartRateBpm, 112)
        XCTAssertEqual(digest.longestStreakDays, 2)
        XCTAssertEqual(digest.dayKey, "2026-12-10")

        let summary = digest.deterministicSummary
        XCTAssertTrue(summary.contains("4 treinos de musculação"), summary)
        XCTAssertTrue(summary.contains("6h 09m"), summary)
        XCTAssertLessThanOrEqual(summary.count, WeeklyActivityDigest.maxSummaryLength)
    }

    func testDeterministicSummaryAdaptsToActivityStatus() {
        let workouts = [workout(daysAgo: 0, minutes: 30), workout(daysAgo: 2, minutes: 45)]
        var texts: [ActivityStatus: String] = [:]
        for status in ActivityStatus.allCases {
            let digest = WeeklyActivityDigest.build(
                workouts: workouts,
                referenceDate: referenceDate,
                status: status,
                calendar: calendar
            )
            let text = digest.deterministicSummary
            XCTAssertLessThanOrEqual(text.count, WeeklyActivityDigest.maxSummaryLength)
            XCTAssertTrue(text.contains("1h 15m"), text)
            XCTAssertFalse(text.lowercased().contains("diagnóstico"))
            texts[status] = text
        }
        XCTAssertTrue(texts[.sick]?.contains("descanso") ?? false)
        XCTAssertTrue(texts[.injured]?.contains("lesão") ?? false)
        XCTAssertTrue(texts[.onABreak]?.contains("Pausa") ?? false)
        XCTAssertEqual(Set(texts.values).count, ActivityStatus.allCases.count)

        let empty = WeeklyActivityDigest.build(workouts: [], referenceDate: referenceDate, status: .active, calendar: calendar)
        XCTAssertEqual(empty.workoutCount, 0)
        XCTAssertEqual(empty.formattedDuration, "0h 00m")
        XCTAssertTrue(empty.deterministicSummary.contains("Nenhum treino"))
    }

    func testMixedSportsAndStreakPhrase() {
        let workouts = [
            workout(daysAgo: 0, minutes: 40, name: "Corrida", code: 37),
            workout(daysAgo: 1, minutes: 60),
            workout(daysAgo: 2, minutes: 50, name: "Corrida", code: 37),
            workout(daysAgo: 3, minutes: 45, name: "Corrida", code: 37),
            workout(daysAgo: 5, minutes: 70, name: "Ciclismo", code: 13)
        ]
        let digest = WeeklyActivityDigest.build(workouts: workouts, referenceDate: referenceDate, status: .active, calendar: calendar)
        XCTAssertEqual(digest.workoutCount, 5)
        XCTAssertEqual(digest.longestStreakDays, 4)
        XCTAssertEqual(digest.sportCounts.map(\.name), ["Corrida", "Ciclismo", "Musculação"])
        let text = digest.deterministicSummary
        XCTAssertTrue(text.contains("5 treinos (corrida, ciclismo e musculação)"), text)
        XCTAssertTrue(text.contains("4 dias seguidos"), text)
        XCTAssertTrue(digest.detailLines.contains("Modalidades: 3x Corrida, 1x Ciclismo, 1x Musculação"))
        XCTAssertTrue(digest.aiPrompt.contains("220 caracteres"))
        XCTAssertTrue(digest.aiPrompt.contains("português do Brasil"))
    }

    // MARK: - 3. Chave de cache

    func testCacheKeyIsDeterministicAndChangesWithNewWorkoutOrStatus() {
        var workouts = [workout(daysAgo: 0, minutes: 50), workout(daysAgo: 2, minutes: 40)]
        let first = WeeklyActivityDigest.build(workouts: workouts, referenceDate: referenceDate, status: .active, calendar: calendar)
        let again = WeeklyActivityDigest.build(workouts: workouts, referenceDate: referenceDate, status: .active, calendar: calendar)
        XCTAssertEqual(first.cacheKey, again.cacheKey)
        XCTAssertTrue(first.cacheKey.hasPrefix("coach-"))

        workouts.append(workout(daysAgo: 1, minutes: 35))
        let withNewWorkout = WeeklyActivityDigest.build(workouts: workouts, referenceDate: referenceDate, status: .active, calendar: calendar)
        XCTAssertNotEqual(first.cacheKey, withNewWorkout.cacheKey)

        let sick = WeeklyActivityDigest.build(workouts: workouts, referenceDate: referenceDate, status: .sick, calendar: calendar)
        XCTAssertNotEqual(withNewWorkout.cacheKey, sick.cacheKey)

        let nextDay = calendar.date(byAdding: .day, value: 1, to: referenceDate) ?? referenceDate
        let tomorrow = WeeklyActivityDigest.build(workouts: workouts, referenceDate: nextDay, status: .active, calendar: calendar)
        XCTAssertNotEqual(withNewWorkout.cacheKey, tomorrow.cacheKey)
    }

    func testClampKeepsTextWithinLimit() {
        let long = String(repeating: "Treino forte e consistente nesta semana. ", count: 12)
        let clamped = WeeklyActivityDigest.clamp(long)
        XCTAssertLessThanOrEqual(clamped.count, WeeklyActivityDigest.maxSummaryLength)
        XCTAssertTrue(clamped.hasSuffix("."))
        XCTAssertEqual(WeeklyActivityDigest.clamp("  \"Curto e direto.\"  "), "Curto e direto.")
    }

    @MainActor
    func testServiceUsesInstantDeterministicTextInMockMode() {
        let defaults = UserDefaults(suiteName: "ActivityCoachSummaryTests.\(UUID().uuidString)") ?? .standard
        let service = WeeklyActivityCoachSummaryService(defaults: defaults)
        XCTAssertEqual(service.source, .placeholder)

        let digest = WeeklyActivityDigest.build(
            workouts: [workout(daysAgo: 0, minutes: 61)],
            referenceDate: referenceDate,
            status: .active,
            calendar: calendar
        )
        service.update(
            digest: digest,
            isMock: true,
            assistant: HealthAssistant(defaults: defaults),
            canReleaseLocalModel: { true }
        )
        XCTAssertEqual(service.source, .deterministic)
        XCTAssertFalse(service.isGenerating)
        XCTAssertEqual(service.text, digest.deterministicSummary)

        let seed = service.chatSeed
        XCTAssertNotNil(seed)
        XCTAssertTrue(seed?.openingMessage.contains("1h 01m") ?? false)
        XCTAssertFalse(seed?.suggestedQuestion.isEmpty ?? true)
    }

    // MARK: - 4. Balão 8-bits (grade sem distorção)

    func testPixelSpeechBubbleGridKeepsCornersAndTailFixed() {
        for bodyRows in [14, 20, 28] {
            let grid = PixelSpeechBubbleGrid(columns: 110, bodyRows: bodyRows)
            XCTAssertEqual(grid.rows, bodyRows + grid.tailRows)
            // Cantos em degraus idênticos, independente da altura do texto.
            XCTAssertEqual(grid.cell(column: 0, row: 0), .empty)
            XCTAssertEqual(grid.cell(column: 2, row: 0), .empty)
            XCTAssertEqual(grid.cell(column: 3, row: 0), .outline)
            XCTAssertEqual(grid.cell(column: 0, row: 3), .outline)
            XCTAssertEqual(grid.cell(column: grid.columns - 1, row: bodyRows - 1), .empty)
            // Faixa interna azul no topo, vermelha na direita.
            XCTAssertEqual(grid.cell(column: 40, row: 1), .navy)
            XCTAssertEqual(grid.cell(column: grid.columns - 2, row: bodyRows / 2), .red)
            XCTAssertEqual(grid.cell(column: 40, row: bodyRows - 2), .red)
            XCTAssertEqual(grid.cell(column: 40, row: bodyRows / 2), .fill)
            // Cauda inferior esquerda: ponta preenchida na última linha.
            XCTAssertLessThan(grid.tailStart, grid.columns / 2)
            XCTAssertNotEqual(grid.cell(column: grid.tailTipColumn, row: grid.rows - 1), .empty)
            XCTAssertEqual(grid.cell(column: grid.tailStart + grid.tailWidth, row: grid.rows - 1), .empty)
        }
    }
}
