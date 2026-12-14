import Foundation
import UIKit
import XCTest
@testable import VitalPulseWatch

/// Watch 42mm UI v3: resolver de assets temáticos, sprites no bundle do relógio e Monitor de Saúde.
final class WatchRedesignTests: XCTestCase {
    private let allThemes = ["light", "darkGray", "megaDark", "eightBit", "pitWall", "solarpunk", "artDeco", "californiaSurf"]
    private let illustrated: Set<String> = ["pitWall", "solarpunk", "artDeco", "californiaSurf"]
    private var appBundle: Bundle { Bundle(for: WatchSyncManager.self) }

    func testResolverReturnsBundledMascotForEveryThemeAndZone() {
        XCTAssertEqual(WatchThemeAssetResolver.allSpriteNames.count, 60)
        var mascots = Set<String>()
        for theme in allThemes {
            let resolver = WatchThemeAssetResolver(themeAccentModeRaw: theme)
            XCTAssertEqual(resolver.usesPixelInterpolation, !illustrated.contains(theme), theme)
            for zone in StressZone.allCases {
                let name = resolver.stressCharacterAsset(for: zone)
                mascots.insert(name)
                XCTAssertTrue(WatchThemeAssetResolver.allSpriteNames.contains(name), name)
                XCTAssertNotNil(UIImage(named: name, in: appBundle, with: nil), "\(theme)/\(zone): \(name) fora do bundle do Watch")
            }
        }
        // Temas base + 8-Bit compartilham os mascotes pixelados; os 4 ilustrados têm lotes próprios.
        XCTAssertEqual(mascots.count, 20)
        XCTAssertEqual(WatchThemeAssetResolver(themeAccentModeRaw: "californiaSurf").stressCharacterAsset(for: .great), "wt_stress_cs_great")
        XCTAssertEqual(WatchThemeAssetResolver(themeAccentModeRaw: "megaDark").stressCharacterAsset(for: .overload), "wt_stress_px_overload")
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
        XCTAssertEqual(WatchSyncManager.parseInitialPage(from: ["-watchInitialPage", "9"]), 3)
        XCTAssertEqual(WatchSyncManager.parseInitialPage(from: ["-watchInitialPage", "x"]), 0)
        XCTAssertEqual(WatchSyncManager.parseInitialPage(from: []), 0)
    }

    func testSnapshotStaysUnder32KBOnWatch() throws {
        let mock = WatchSyncSnapshot.mockSample(for: Date()).applyingTheme("californiaSurf")
        XCTAssertLessThan(try mock.encodedJSON().count, WatchSyncSnapshot.maxPayloadBytes)
        XCTAssertNil(try WatchSyncSnapshot.decode(from: Data("{}".utf8)).oxygenSaturationPercent)
    }
}
