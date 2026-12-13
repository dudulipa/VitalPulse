import Foundation
import SwiftUI
import UIKit
import XCTest
@testable import VitalPulse

final class CaliforniaSurfThemeTests: XCTestCase {

    // MARK: - 1. Modo, Parsing & Paleta Califórnia Surf 70

    func testCaliforniaSurfThemeModeParsingAndPaletteAnchors() {
        XCTAssertEqual(AppThemeMode.allCases.last, .californiaSurf)
        XCTAssertEqual(AppThemeMode.signatureModes.last, .californiaSurf)
        XCTAssertEqual(AppThemeMode.classicModes + AppThemeMode.signatureModes, AppThemeMode.allCases)

        XCTAssertEqual(AppThemeMode.californiaSurf.title, "Califórnia Surf 70")
        XCTAssertEqual(AppThemeMode.californiaSurf.preferredColorScheme, .dark)
        XCTAssertTrue(AppThemeMode.californiaSurf.isCaliforniaSurf)
        XCTAssertFalse(AppThemeMode.californiaSurf.isArtDeco)

        for alias in ["californiaSurf", "california_surf", "california-surf", "Califórnia Surf 70", "surf", "califórnia"] {
            XCTAssertEqual(AppThemeMode.parse(from: alias), .californiaSurf, alias)
        }

        let palette = ThemePalette.forMode(.californiaSurf)
        XCTAssertTrue(palette.isCaliforniaSurf)
        XCTAssertEqual(palette.backgroundHex, 0x161221)
        XCTAssertEqual(palette.surfaceHex, 0x211B2E)
        XCTAssertEqual(palette.surfaceElevatedHex, 0x2B233D)
        XCTAssertEqual(palette.accent, palette.californiaSurfOrange)
        XCTAssertEqual(palette.batteryHigh, palette.californiaSurfPalm)
        XCTAssertEqual(palette.metricSleep, palette.californiaSurfTurquoise)
        XCTAssertEqual(palette.statusAlert, palette.californiaSurfCoral)
        XCTAssertFalse(palette.usesStepChartInterpolation)
        for other in AppThemeMode.allCases where other != .californiaSurf {
            XCTAssertNotEqual(palette, ThemePalette.forMode(other), "\(other)")
        }
    }

    // MARK: - 1b. Os 8 Modos & Retrocompatibilidade Codable

    func testAllEightThemeModesRoundTripThroughCodable() throws {
        XCTAssertEqual(AppThemeMode.allCases.count, 8)
        for mode in AppThemeMode.allCases {
            let data = try JSONEncoder().encode([mode])
            XCTAssertEqual(try JSONDecoder().decode([AppThemeMode].self, from: data), [mode])
        }
        XCTAssertEqual(AppThemeMode.californiaSurf.rawValue, "californiaSurf")

        // Valores gravados antes do 8º tema continuam decodificando sem mudança.
        let legacy = Data(#"["light","darkGray","megaDark","eightBit","pitWall","solarpunk","artDeco"]"#.utf8)
        XCTAssertEqual(
            try JSONDecoder().decode([AppThemeMode].self, from: legacy),
            [.light, .darkGray, .megaDark, .eightBit, .pitWall, .solarpunk, .artDeco]
        )
    }

    // MARK: - 2. ThemeAssetResolver (Roteamento, Interpolação Suave, Rótulos & Scrim)

    func testThemeAssetResolverCaliforniaSurfRouting() {
        let resolver = ThemeAssetResolver(mode: .californiaSurf)
        XCTAssertFalse(resolver.usesPixelInterpolation)
        XCTAssertTrue(resolver.usesThemedRasterIcons)

        XCTAssertEqual(resolver.stressCharacterAsset(for: .great), "cs_stress_char_great")
        XCTAssertEqual(resolver.stressCharacterAsset(for: .overload), "cs_stress_char_overload")
        XCTAssertEqual(resolver.stressFaceAsset(for: .low), "cs_stress_face_low")
        XCTAssertEqual(resolver.stressFaceAsset(for: .high), "cs_stress_face_high")
        XCTAssertEqual(resolver.stressBackgroundAsset(for: .normal), "cs_stress_bg_normal")
        XCTAssertEqual(resolver.stressBackgroundAsset(for: .payAttention), "cs_stress_bg_pay_attention")
        XCTAssertEqual(resolver.activityCoachAsset, "cs_activity_coach")
        XCTAssertEqual(resolver.activityBackgroundAsset, "cs_activity_bg")
        XCTAssertEqual(resolver.stressZoneSubtitle(for: .great), "ONDA PERFEITA // GREAT")
        XCTAssertEqual(resolver.stressZoneSubtitle(for: .normal), "MARÉ CALMA // NORMAL")
        XCTAssertEqual(resolver.stressZoneSubtitle(for: .payAttention), "VENTO FORTE // PAY ATTENTION")
        XCTAssertEqual(resolver.stressZoneSubtitle(for: .overload), "CALDO GIGANTE // OVERLOAD")
        XCTAssertEqual(resolver.stressMatrixSubtitle(for: .low), "ONDA PERFEITA")
        XCTAssertEqual(resolver.stressMatrixSubtitle(for: .high), "CALDO GIGANTE")

        for zone in StressZone.allCases {
            let scrim = resolver.stressBackgroundScrim(for: zone, isLight: false)
            XCTAssertGreaterThan(scrim, 0.35)
            XCTAssertLessThan(scrim, 0.70)
        }

        for key in VitalIconKey.allCases {
            XCTAssertTrue(resolver.iconAsset(for: key)?.hasPrefix("cs_icon_") ?? false, key.rawValue)
        }
        XCTAssertEqual(resolver.iconAsset(for: .battery), "cs_icon_battery")
        XCTAssertEqual(resolver.iconAsset(for: .goal), "cs_icon_trophy")
    }

    // MARK: - 3. Os 25 Assets de CaliforniaSurfTheme no Bundle (com alfa nos recortes)

    func testAllTwentyFiveCaliforniaSurfAssetsExistInBundle() {
        let appBundle = Bundle(for: AppState.self)
        XCTAssertEqual(CaliforniaSurfAsset.allCases.count, 25)
        XCTAssertEqual(CaliforniaSurfAsset.iconAssets.count, 12)

        for asset in CaliforniaSurfAsset.allCases {
            let image = UIImage(named: asset.rawValue, in: appBundle, compatibleWith: nil)
                ?? UIImage(named: asset.rawValue, in: .main, compatibleWith: nil)
            XCTAssertNotNil(image, "Asset Califórnia Surf '\(asset.rawValue)' ausente em Assets.xcassets/CaliforniaSurfTheme")
        }

        for cutout in [CaliforniaSurfAsset.stressCharOverload, .stressFaceHigh, .activityCoach, .iconTrophy] {
            if let cg = (UIImage(named: cutout.rawValue, in: appBundle, compatibleWith: nil)
                ?? UIImage(named: cutout.rawValue, in: .main, compatibleWith: nil))?.cgImage {
                XCTAssertTrue(
                    [.premultipliedLast, .premultipliedFirst, .last, .first].contains(cg.alphaInfo),
                    "Recorte '\(cutout.rawValue)' deve ter canal alfa"
                )
            }
        }
    }

    // MARK: - 4. Launch Argument & WatchSyncSnapshot

    @MainActor
    func testCaliforniaSurfLaunchArgumentAndWatchFlag() throws {
        let suiteName = "VitalPulse.CaliforniaSurfTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseCaliforniaSurfTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let state = AppState(
            persistence: AppPersistence(defaults: defaults),
            summaryCache: DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("cache", isDirectory: true)),
            journalStore: JournalStore(baseURL: tempDir.appendingPathComponent("journal", isDirectory: true)),
            defaults: defaults,
            arguments: ["-useMockData", "-appTheme", "californiaSurf"]
        )
        XCTAssertEqual(state.selectedTheme, .californiaSurf)
        XCTAssertEqual(state.themePalette.mode, .californiaSurf)

        for mode in AppThemeMode.allCases {
            let snapshot = WatchSyncSnapshot.mockSample(for: Date()).applyingTheme(mode.rawValue)
            XCTAssertEqual(snapshot.isCaliforniaSurfTheme, mode == .californiaSurf, mode.rawValue)
            XCTAssertLessThan(try snapshot.encodedJSON().count, 32_768)
        }
    }
}
