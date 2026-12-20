import Foundation
import SwiftUI
import UIKit
import XCTest
@testable import VitalPulse

final class PitWallThemeTests: XCTestCase {

    // MARK: - 1. Os 5 Temas, Parsing & Paleta Pit Wall F1

    func testPitWallThemeModeParsingAndPaletteAnchors() throws {
        XCTAssertEqual(AppThemeMode.allCases, [.light, .darkGray, .megaDark, .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf])
        XCTAssertEqual(AppThemeMode.pitWall.title, "Pit Wall F1")
        XCTAssertEqual(AppThemeMode.pitWall.preferredColorScheme, .dark)
        XCTAssertTrue(AppThemeMode.pitWall.isDark)
        XCTAssertTrue(AppThemeMode.pitWall.isPitWall)
        XCTAssertFalse(AppThemeMode.pitWall.isEightBit)

        // Parsing flexível e Codable
        XCTAssertEqual(AppThemeMode.parse(from: "pitWall"), .pitWall)
        XCTAssertEqual(AppThemeMode.parse(from: "pit_wall"), .pitWall)
        XCTAssertEqual(AppThemeMode.parse(from: "pit-wall"), .pitWall)
        XCTAssertEqual(AppThemeMode.parse(from: "f1"), .pitWall)
        let data = try JSONEncoder().encode(AppThemeMode.pitWall)
        XCTAssertEqual(try JSONDecoder().decode(AppThemeMode.self, from: data), .pitWall)

        let palette = ThemePalette.forMode(.pitWall)
        XCTAssertTrue(palette.isPitWall)
        XCTAssertEqual(palette.backgroundHex, 0x0B0D11)
        XCTAssertEqual(palette.surfaceHex, 0x141820)
        XCTAssertEqual(palette.surfaceElevatedHex, 0x1B202B)
        XCTAssertFalse(palette.usesStepChartInterpolation)
    }

    // MARK: - 2. ThemeAssetResolver (Roteamento, Interpolação Retina vs Pixel e Scrim)

    func testThemeAssetResolverRoutingAndInterpolationRules() {
        let pitWall = ThemeAssetResolver(mode: .pitWall)
        let eightBit = ThemeAssetResolver(mode: .eightBit)
        let megaDark = ThemeAssetResolver(mode: .megaDark)

        // Regra crítica de interpolação: .none apenas quando usesPixelInterpolation == true
        XCTAssertFalse(pitWall.usesPixelInterpolation)
        XCTAssertTrue(eightBit.usesPixelInterpolation)
        XCTAssertFalse(megaDark.usesPixelInterpolation)

        // Stress characters, faces, backgrounds e legendas técnicas Pit Wall F1
        XCTAssertEqual(pitWall.stressCharacterAsset(for: .great), "pw_stress_char_great")
        XCTAssertEqual(pitWall.stressCharacterAsset(for: .normal), "pw_stress_char_normal")
        XCTAssertEqual(pitWall.stressCharacterAsset(for: .payAttention), "pw_stress_char_pay_attention")
        XCTAssertEqual(pitWall.stressCharacterAsset(for: .overload), "pw_stress_char_overload")

        XCTAssertEqual(pitWall.stressFaceAsset(for: .low), "pw_stress_face_low")
        XCTAssertEqual(pitWall.stressFaceAsset(for: .normal), "pw_stress_face_normal")
        XCTAssertEqual(pitWall.stressFaceAsset(for: .high), "pw_stress_face_high")

        XCTAssertEqual(pitWall.stressBackgroundAsset(for: .great), "pw_stress_bg_great")
        XCTAssertEqual(pitWall.stressBackgroundAsset(for: .normal), "pw_stress_bg_normal")
        XCTAssertEqual(pitWall.stressBackgroundAsset(for: .payAttention), "pw_stress_bg_pay_attention")
        XCTAssertEqual(pitWall.stressBackgroundAsset(for: .overload), "pw_stress_bg_overload")

        XCTAssertEqual(pitWall.stressZoneSubtitle(for: .great), "P1 COOL")
        XCTAssertEqual(pitWall.stressZoneSubtitle(for: .normal), "NOMINAL")
        XCTAssertEqual(pitWall.stressZoneSubtitle(for: .payAttention), "YELLOW FLAG")
        XCTAssertEqual(pitWall.stressZoneSubtitle(for: .overload), "OVERHEAT")

        // Activity Coach & Cenário
        XCTAssertEqual(pitWall.activityCoachAsset, "pw_activity_coach")
        XCTAssertEqual(pitWall.activityBackgroundAsset, "pw_activity_bg")
        XCTAssertEqual(eightBit.activityCoachAsset, "activity_coach_avatar")
        XCTAssertEqual(eightBit.activityBackgroundAsset, "activity_gym_bg")
        XCTAssertEqual(megaDark.activityBackgroundAsset, "default_activity_bg")

        // Scrim calibrado por cenário
        for zone in StressZone.allCases {
            let scrim = pitWall.stressBackgroundScrim(for: zone, isLight: false)
            XCTAssertGreaterThan(scrim, 0.30)
            XCTAssertLessThan(scrim, 0.75)
        }

        // Ícones HUD resolvidos para todas as chaves lógicas no Pit Wall F1 e nil nos temas padrão
        for key in VitalIconKey.allCases {
            let pwIcon = pitWall.iconAsset(for: key)
            XCTAssertNotNil(pwIcon, "PitWall deve resolver ícone para \(key.rawValue)")
            XCTAssertTrue(pwIcon?.hasPrefix("pw_icon_") ?? false)
            XCTAssertNil(megaDark.iconAsset(for: key), "Temas padrão devem preservar SF Symbols")
            XCTAssertNotNil(eightBit.iconAsset(for: key))
        }
    }

    // MARK: - 3. Todos os 25 Assets de PitWallTheme no Bundle

    func testAllTwentyFivePitWallAssetsExistInBundle() {
        let appBundle = Bundle(for: AppState.self)

        let expectedAssetNames: [String] = [
            // 4 Pilotos Stress
            "pw_stress_char_great",
            "pw_stress_char_normal",
            "pw_stress_char_pay_attention",
            "pw_stress_char_overload",
            // 3 Carinhas Capacete Stress
            "pw_stress_face_low",
            "pw_stress_face_normal",
            "pw_stress_face_high",
            // 4 Cenários Stress
            "pw_stress_bg_great",
            "pw_stress_bg_normal",
            "pw_stress_bg_pay_attention",
            "pw_stress_bg_overload",
            // 2 Palco Activity
            "pw_activity_coach",
            "pw_activity_bg",
            // 12 Ícones HUD
            "pw_icon_heart",
            "pw_icon_ers",
            "pw_icon_sleep",
            "pw_icon_lungs",
            "pw_icon_hrv",
            "pw_icon_temp",
            "pw_icon_spo2",
            "pw_icon_flame",
            "pw_icon_timer",
            "pw_icon_flag",
            "pw_icon_dna",
            "pw_icon_radio"
        ]

        XCTAssertEqual(expectedAssetNames.count, 25)
        XCTAssertEqual(Set(PitWallAsset.allCases.map(\.rawValue)), Set(expectedAssetNames))

        for name in expectedAssetNames {
            let image = UIImage(named: name, in: appBundle, compatibleWith: nil)
                ?? UIImage(named: name, in: .main, compatibleWith: nil)
            XCTAssertNotNil(image, "Asset Pit Wall F1 '\(name)' ausente em Assets.xcassets/PitWallTheme")
            if let image {
                XCTAssertGreaterThan(image.size.width, 0, "Largura inválida em '\(name)'")
                XCTAssertGreaterThan(image.size.height, 0, "Altura inválida em '\(name)'")
            }
        }

        // Verifica transparência real nos recortes (pilotos, coach, carinhas, ícones)
        for alphaAsset in ["pw_stress_char_great", "pw_stress_face_low", "pw_activity_coach", "pw_icon_ers"] {
            if let img = UIImage(named: alphaAsset, in: appBundle, compatibleWith: nil)
                ?? UIImage(named: alphaAsset, in: .main, compatibleWith: nil),
               let cg = img.cgImage {
                XCTAssertTrue(
                    [.premultipliedLast, .premultipliedFirst, .last, .first].contains(cg.alphaInfo),
                    "Cutout '\(alphaAsset)' deve possuir canal alfa transparente"
                )
            }
        }
    }

    // MARK: - 4. Sincronia Activity (7 dias por padrão) & WatchSyncSnapshot < 32 KB

    @MainActor
    func testActivityDefaultPeriodIsSevenDaysToMatchCoachDigest() {
        let suiteName = "VitalPulse.PitWallActivitySync.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Falha ao criar UserDefaults isolado")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulsePitWallTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let state = AppState(
            persistence: AppPersistence(defaults: defaults),
            summaryCache: DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("cache", isDirectory: true)),
            journalStore: JournalStore(baseURL: tempDir.appendingPathComponent("journal", isDirectory: true)),
            defaults: defaults,
            arguments: ["-useMockData", "-appTheme", "pitWall"]
        )
        XCTAssertEqual(state.selectedActivityPeriod, .days7)
        XCTAssertEqual(state.selectedTheme, .pitWall)
    }

    func testWatchSyncSnapshotTransportsPitWallThemeUnderPayloadBudget() throws {
        let snapshot = WatchSyncSnapshot.mockSample(for: Date())
            .applyingTheme(AppThemeMode.pitWall.rawValue)

        XCTAssertEqual(snapshot.themeAccentModeRaw, "pitWall")
        XCTAssertTrue(snapshot.isPitWallTheme)
        XCTAssertFalse(snapshot.isEightBitTheme)

        let data = try snapshot.encodedJSON()
        XCTAssertLessThan(data.count, 32_768, "WatchSyncSnapshot deve ficar estritamente abaixo de 32 KB")

        let decoded = try WatchSyncSnapshot.decode(from: data)
        XCTAssertEqual(decoded.themeAccentModeRaw, "pitWall")
        XCTAssertTrue(decoded.isPitWallTheme)

        // Retrocompatibilidade decodeIfPresent sem themeAccentModeRaw
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json.removeValue(forKey: "themeAccentModeRaw")
        let legacyData = try JSONSerialization.data(withJSONObject: json)
        let decodedLegacy = try WatchSyncSnapshot.decode(from: legacyData)
        XCTAssertNil(decodedLegacy.themeAccentModeRaw)
        XCTAssertFalse(decodedLegacy.isPitWallTheme)
    }
}
