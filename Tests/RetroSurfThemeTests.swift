import Foundation
import SwiftUI
import UIKit
import XCTest
@testable import VitalPulse

final class RetroSurfThemeTests: XCTestCase {

    // MARK: - 1. Modo, Parsing & Paleta Retro Surf 70s

    func testRetroSurfThemeModeParsingAndPaletteAnchors() {
        XCTAssertEqual(AppThemeMode.allCases.last, .retroSurf)
        XCTAssertEqual(AppThemeMode.signatureModes.last, .retroSurf)
        XCTAssertEqual(AppThemeMode.classicModes + AppThemeMode.signatureModes, AppThemeMode.allCases)

        XCTAssertEqual(AppThemeMode.retroSurf.title, "Retro Surf 70s")
        XCTAssertEqual(AppThemeMode.retroSurf.preferredColorScheme, .dark)
        XCTAssertTrue(AppThemeMode.retroSurf.isRetroSurf)
        XCTAssertFalse(AppThemeMode.retroSurf.isArtDeco)

        for alias in ["retroSurf", "retro_surf", "retro-surf", "Retro Surf 70s", "surf", "70s", "califórnia"] {
            XCTAssertEqual(AppThemeMode.parse(from: alias), .retroSurf, alias)
        }

        let palette = ThemePalette.forMode(.retroSurf)
        XCTAssertTrue(palette.isRetroSurf)
        XCTAssertEqual(palette.backgroundHex, 0x1A1530)
        XCTAssertEqual(palette.surfaceHex, 0x251D3F)
        XCTAssertEqual(palette.surfaceElevatedHex, 0x2F2550)
        XCTAssertEqual(palette.accent, palette.retroSurfOrange)
        XCTAssertFalse(palette.usesStepChartInterpolation)
        for other in AppThemeMode.allCases where other != .retroSurf {
            XCTAssertNotEqual(palette, ThemePalette.forMode(other), "\(other)")
        }
    }

    // MARK: - 2. ThemeAssetResolver (Roteamento, Interpolação Suave, Rótulos & Scrim)

    func testThemeAssetResolverRetroSurfRouting() {
        let resolver = ThemeAssetResolver(mode: .retroSurf)
        XCTAssertFalse(resolver.usesPixelInterpolation)
        XCTAssertTrue(resolver.usesThemedRasterIcons)

        XCTAssertEqual(resolver.stressCharacterAsset(for: .great), "rs_stress_char_great")
        XCTAssertEqual(resolver.stressCharacterAsset(for: .overload), "rs_stress_char_overload")
        XCTAssertEqual(resolver.stressFaceAsset(for: .low), "rs_stress_face_low")
        XCTAssertEqual(resolver.stressFaceAsset(for: .high), "rs_stress_face_high")
        XCTAssertEqual(resolver.stressBackgroundAsset(for: .normal), "rs_stress_bg_normal")
        XCTAssertEqual(resolver.stressBackgroundAsset(for: .payAttention), "rs_stress_bg_pay_attention")
        XCTAssertEqual(resolver.activityCoachAsset, "rs_activity_coach")
        XCTAssertEqual(resolver.activityBackgroundAsset, "rs_activity_bg")
        XCTAssertEqual(resolver.stressZoneSubtitle(for: .overload), "VACA // OVERLOAD")
        XCTAssertEqual(resolver.stressMatrixSubtitle(for: .low), "MAR CALMO")

        for zone in StressZone.allCases {
            let scrim = resolver.stressBackgroundScrim(for: zone, isLight: false)
            XCTAssertGreaterThan(scrim, 0.35)
            XCTAssertLessThan(scrim, 0.70)
        }

        for key in VitalIconKey.allCases {
            XCTAssertTrue(resolver.iconAsset(for: key)?.hasPrefix("rs_icon_") ?? false, key.rawValue)
        }
    }

    // MARK: - 3. Os 25 Assets de RetroSurfTheme no Bundle (com alfa nos recortes)

    func testAllTwentyFiveRetroSurfAssetsExistInBundle() {
        let appBundle = Bundle(for: AppState.self)
        XCTAssertEqual(RetroSurfAsset.allCases.count, 25)
        XCTAssertEqual(RetroSurfAsset.iconAssets.count, 12)

        for asset in RetroSurfAsset.allCases {
            let image = UIImage(named: asset.rawValue, in: appBundle, compatibleWith: nil)
                ?? UIImage(named: asset.rawValue, in: .main, compatibleWith: nil)
            XCTAssertNotNil(image, "Asset Retro Surf '\(asset.rawValue)' ausente em Assets.xcassets/RetroSurfTheme")
        }

        for cutout in [RetroSurfAsset.stressCharOverload, .stressFaceHigh, .activityCoach, .iconGoal] {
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
    func testRetroSurfLaunchArgumentAndWatchFlag() throws {
        let suiteName = "VitalPulse.RetroSurfTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseRetroSurfTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let state = AppState(
            persistence: AppPersistence(defaults: defaults),
            summaryCache: DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("cache", isDirectory: true)),
            journalStore: JournalStore(baseURL: tempDir.appendingPathComponent("journal", isDirectory: true)),
            defaults: defaults,
            arguments: ["-useMockData", "-appTheme", "retroSurf"]
        )
        XCTAssertEqual(state.selectedTheme, .retroSurf)
        XCTAssertEqual(state.themePalette.mode, .retroSurf)

        for mode in AppThemeMode.allCases {
            let snapshot = WatchSyncSnapshot.mockSample(for: Date()).applyingTheme(mode.rawValue)
            XCTAssertEqual(snapshot.isRetroSurfTheme, mode == .retroSurf, mode.rawValue)
            XCTAssertLessThan(try snapshot.encodedJSON().count, 32_768)
        }
    }
}
