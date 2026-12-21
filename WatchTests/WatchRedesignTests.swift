import Foundation
import UIKit
import XCTest
@testable import VitalPulseWatch

/// Watch 42mm UI v3 (5 páginas): resolver de assets temáticos, sprites/cenários no bundle do relógio e Monitor de Saúde.
final class WatchRedesignTests: XCTestCase {
    private let allThemes = ["light", "darkGray", "megaDark", "eightBit", "pitWall", "solarpunk", "artDeco", "californiaSurf"]
    private var appBundle: Bundle { Bundle(for: WatchSyncManager.self) }

    func testResolverReturnsBundledMascotForEveryThemeAndZone() {
        XCTAssertEqual(WatchThemeAssetResolver.allSpriteNames.count, 64)
        var mascots = Set<String>()
        for theme in allThemes {
            let resolver = WatchThemeAssetResolver(themeAccentModeRaw: theme)
            XCTAssertEqual(resolver.usesPixelInterpolation, theme == "eightBit", theme)
            for zone in StressZone.allCases {
                let name = resolver.stressCharacterAsset(for: zone)
                mascots.insert(name)
                XCTAssertTrue(WatchThemeAssetResolver.allSpriteNames.contains(name), name)
                XCTAssertNotNil(UIImage(named: name, in: appBundle, with: nil), "\(theme)/\(zone): \(name) fora do bundle do Watch")
            }
        }
        // Temas base têm os bonecos modernos `df`; 8-Bit e os 4 ilustrados têm lotes próprios.
        XCTAssertEqual(mascots.count, 24)
        XCTAssertEqual(WatchThemeAssetResolver(themeAccentModeRaw: "californiaSurf").stressCharacterAsset(for: .great), "wt_stress_cs_great")
        XCTAssertEqual(WatchThemeAssetResolver(themeAccentModeRaw: "megaDark").stressCharacterAsset(for: .overload), "wt_stress_df_overload")
        XCTAssertEqual(WatchThemeAssetResolver(themeAccentModeRaw: "eightBit").stressCharacterAsset(for: .overload), "wt_stress_px_overload")
    }

    func testResolverIconsAndSymbolFallback() {
        for theme in allThemes {
            let resolver = WatchThemeAssetResolver(themeAccentModeRaw: theme)
            for key in BiomarkerKey.allCases {
                if let name = resolver.iconAsset(for: key) {
                    XCTAssertNotNil(UIImage(named: name, in: appBundle, with: nil), "\(theme): \(name) fora do bundle")
                } else {
                    XCTAssertEqual(resolver.visualTheme, .classic, "\(theme)/\(key) sem ícone temático")
                }
            }
        }
        XCTAssertEqual(WatchThemeAssetResolver(themeAccentModeRaw: "pitWall").iconAsset(for: .spo2), "wt_icon_pw_spo2")
        XCTAssertNil(WatchThemeAssetResolver(themeAccentModeRaw: "light").iconAsset(for: .spo2))
        XCTAssertEqual(BiomarkerKey.spo2.fallbackSymbol, "drop.fill", "SpO2 nunca usa a antena genérica")
        XCTAssertFalse(BiomarkerKey.allCases.contains { $0.fallbackSymbol.contains("antenna") || $0.fallbackSymbol.contains("radiowaves") })
    }

    func testVitalRowsFromMockAreCompleteAndFormatted() {
        let mock = WatchSyncSnapshot.mockSample(for: Date())
        let rows = WatchVitalRow.rows(for: mock)

        XCTAssertEqual(rows.map(\.key), [.respiration, .nocturnalHR, .hrv, .wristTemp, .sleep, .spo2])
        XCTAssertTrue(["VFC (RMSSD)", "VFC (SDNN)"].contains(rows[2].title))
        XCTAssertEqual(rows[5].value, "97%", "SpO2 sem espaço antes do %")
        XCTAssertNil(rows[5].unit)
        XCTAssertNotNil(rows[4].value.range(of: "^[0-9]+h [0-9]{2}m$", options: .regularExpression))
        XCTAssertTrue(rows.allSatisfy { ($0.position ?? -1) >= 0.06 && ($0.position ?? 2) <= 0.94 })
        // Mock: temperatura do pulso 36.1 °C acima da faixa pessoal 35.6–36.0 °C.
        XCTAssertEqual(rows[3].inRange, false)
        XCTAssertEqual(WatchVitalRow.normalCount(in: rows), 5)
    }

    func testTrendButtonsUseDistinctThemeTokens() {
        let themes: [WatchVisualTheme] = [.classic, .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf]
        for theme in themes {
            XCTAssertNotEqual(theme.refreshButtonColor, theme.checkInButtonColor, "\(theme)")
        }
        let pairs = Set(themes.map { "\($0.refreshButtonColor)|\($0.checkInButtonColor)" })
        XCTAssertEqual(pairs.count, themes.count, "cada tema tem seu par de botões")
    }

    func testRangePlacementCentersIdealZone() {
        XCTAssertEqual(WatchVitalRow.placement(value: 50, low: 40, high: 60).position ?? 0, 0.5, accuracy: 0.0001)
        XCTAssertEqual(WatchVitalRow.placement(value: 40, low: 40, high: 60).position ?? 0, WatchVitalRow.zoneStart, accuracy: 0.0001)
        XCTAssertEqual(WatchVitalRow.placement(value: 500, low: 40, high: 60).position, 0.94)
        XCTAssertEqual(WatchVitalRow.placement(value: 61, low: 40, high: 60).inRange, false)
        XCTAssertNil(WatchVitalRow.placement(value: nil, low: 40, high: 60).position)
    }

    func testInitialPageLaunchArgument() {
        XCTAssertEqual(WatchSyncManager.parseInitialPage(from: ["-watchInitialPage", "2"]), 2)
        XCTAssertEqual(WatchSyncManager.parseInitialPage(from: ["-watchInitialPage", "4"]), 4)
        XCTAssertEqual(WatchSyncManager.parseInitialPage(from: ["-watchInitialPage", "9"]), 4)
        XCTAssertEqual(WatchSyncManager.parseInitialPage(from: ["-watchInitialPage", "x"]), 0)
        XCTAssertEqual(WatchSyncManager.parseInitialPage(from: []), 0)
    }

    func testSnapshotStaysUnder32KBOnWatch() throws {
        let mock = WatchSyncSnapshot.mockSample(for: Date()).applyingTheme("californiaSurf")
        XCTAssertLessThan(try mock.encodedJSON().count, WatchSyncSnapshot.maxPayloadBytes)
        XCTAssertNil(try WatchSyncSnapshot.decode(from: Data("{}".utf8)).oxygenSaturationPercent)
    }

    // MARK: - Cenários de Stress (Página 2), 5 páginas e Monitor de Saúde em 3 + 3 cards

    func testStressBackgroundsResolveForEveryThemeAndZone() {
        var scenes = Set<String>()
        for theme in allThemes {
            let resolver = WatchThemeAssetResolver(themeAccentModeRaw: theme)
            for zone in StressZone.allCases {
                guard let name = resolver.stressBackgroundAsset(for: zone) else {
                    return XCTFail("\(theme)/\(zone) sem cenário")
                }
                scenes.insert(name)
                XCTAssertNotNil(UIImage(named: name, in: appBundle, with: nil), "\(theme)/\(zone): \(name) fora do bundle do Watch")
            }
        }
        // Temas base usam os cenários modernos `df`; 8-Bit e os 4 Signature têm lotes próprios.
        XCTAssertEqual(scenes.count, 24)
        for theme in ["light", "darkGray", "megaDark"] {
            XCTAssertEqual(WatchThemeAssetResolver(themeAccentModeRaw: theme).stressBackgroundAsset(for: .great), "wt_stress_bg_df_great")
        }
        let signature = ["pitWall": "pw", "solarpunk": "sp", "artDeco": "ad", "californiaSurf": "cs"]
        for (theme, prefix) in signature {
            XCTAssertEqual(WatchThemeAssetResolver(themeAccentModeRaw: theme).stressBackgroundAsset(for: .overload), "wt_stress_bg_\(prefix)_overload")
        }
        XCTAssertEqual(WatchThemeAssetResolver(themeAccentModeRaw: "eightBit").stressBackgroundAsset(for: .payAttention), "wt_stress_bg_px_pay_attention")
    }

    @MainActor
    func testDashboardHasFivePagesWithSplitHealthMonitor() {
        let mock = WatchSyncSnapshot.mockSample(for: Date())
        XCTAssertEqual(WatchRootDashboardView.pageCount, 5)
        let titles = (0..<WatchRootDashboardView.pageCount).map {
            WatchRootDashboardView.title(for: $0, snapshot: mock, theme: .californiaSurf)
        }
        XCTAssertTrue(titles[0].hasPrefix("Surf · "), titles[0])
        XCTAssertEqual(Array(titles.dropFirst()), ["Stress", "Saúde 1/2 · 5/6", "Saúde 2/2", "24h"])

        XCTAssertEqual(WatchVitalRow.rows(for: mock, page: 0).map(\.key), [.respiration, .nocturnalHR, .hrv])
        XCTAssertEqual(WatchVitalRow.rows(for: mock, page: 1).map(\.key), [.wristTemp, .sleep, .spo2])
        XCTAssertEqual(WatchVitalRow.rows(for: mock, page: 1).last?.value, "97%")
    }

    @MainActor
    func testMockBatteryAndStressOverridesForScreenshots() {
        let manager = WatchSyncManager(
            arguments: ["-useMockData", "-appTheme", "californiaSurf", "-watchMockBattery", "11", "-watchMockStress", "84"],
            cacheURL: FileManager.default.temporaryDirectory.appendingPathComponent("mock-extremes-\(UUID().uuidString).json"),
            activateSession: false
        )
        XCTAssertEqual(manager.snapshot?.batteryLevel, 11)
        XCTAssertEqual(manager.snapshot?.currentStress, 84)
        XCTAssertGreaterThanOrEqual(manager.snapshot?.highestStress ?? 0, 84, "Pico nunca abaixo do atual")
        XCTAssertEqual(WatchTheme.batteryStatusLabel(for: 11), "Recarregar")
        XCTAssertEqual(StressAnalyticsEngine.moodLevel(for: 84), .overload)
        XCTAssertNil(WatchSyncManager.parseMockInt("-watchMockBattery", from: ["-watchMockBattery"]))
    }
}

// MARK: - Revisão do Stress (16/12)

extension WatchRedesignTests {
    /// O Stress do Watch é do dia do snapshot (desde a meia-noite), com a hora da leitura atual.
    func testStressHeroTimeLabelUsesSnapshotDayAndReadingTime() {
        XCTAssertEqual(WatchStressDetailView.heroTimeLabel(day: "Hoje", currentTime: nil), "Hoje")
        let reading = Date(timeIntervalSince1970: 1_781_532_000)
        let label = WatchStressDetailView.heroTimeLabel(day: "20 dez", currentTime: reading)
        XCTAssertEqual(label, "20 dez · \(DateFormat.time.string(from: reading))")
        XCTAssertNil(label.range(of: "AM|PM", options: .regularExpression), label)
    }

    /// Snapshot de ontem (ou sem data legível) nunca aparece como "Hoje".
    @MainActor
    func testDayLabelNeverCallsYesterdayToday() throws {
        func snapshot(dayKey: String) throws -> WatchSyncSnapshot {
            try WatchSyncSnapshot.decode(from: Data(#"{"dayKey":"\#(dayKey)"}"#.utf8))
        }
        let today = Date()
        let yesterday = Calendar.current.addingDays(-1, to: today)
        XCTAssertEqual(WatchRootDashboardView.dayLabel(for: try snapshot(dayKey: DayKey.string(for: today))), "Hoje")
        XCTAssertEqual(
            WatchRootDashboardView.dayLabel(for: try snapshot(dayKey: DayKey.string(for: yesterday))),
            DateFormat.dayMonth.string(from: yesterday)
        )
        XCTAssertEqual(WatchRootDashboardView.dayLabel(for: try snapshot(dayKey: "2026-02-31")), "Sem data")
    }

    /// As pílulas do Watch seguem a mesma régua das carinhas: 25 é Baixo, 26–50 Normal, 51+ Alto.
    func testWatchZonePillsUseSameBoundariesAsMascot() {
        XCTAssertEqual(StressAnalyticsEngine.matrixLevel(for: 25), .low)
        XCTAssertEqual(StressAnalyticsEngine.matrixLevel(for: 50), .normal)
        XCTAssertEqual(StressAnalyticsEngine.matrixLevel(for: 60), .high)
        XCTAssertEqual(StressAnalyticsEngine.moodLevel(for: 60), .payAttention)
    }
}
