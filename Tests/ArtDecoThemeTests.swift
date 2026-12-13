import Foundation
import SwiftUI
import UIKit
import XCTest
@testable import VitalPulse

final class ArtDecoThemeTests: XCTestCase {

    // MARK: - 1. Os 7 Temas, Seções (Clássicos + Signature Skins), Parsing & Paleta Art Déco 1920

    func testArtDecoThemeModeParsingAndPaletteAnchors() throws {
        XCTAssertEqual(
            AppThemeMode.allCases,
            [.light, .darkGray, .megaDark, .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf]
        )
        XCTAssertEqual(AppThemeMode.allCases.count, 8)
        XCTAssertEqual(AppThemeMode.classicModes, [.light, .darkGray, .megaDark])
        XCTAssertEqual(AppThemeMode.signatureModes, [.eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf])
        XCTAssertEqual(AppThemeMode.classicModes + AppThemeMode.signatureModes, AppThemeMode.allCases)

        XCTAssertEqual(AppThemeMode.artDeco.title, "Art Déco 1920")
        XCTAssertEqual(AppThemeMode.artDeco.preferredColorScheme, .dark)
        XCTAssertTrue(AppThemeMode.artDeco.isDark)
        XCTAssertTrue(AppThemeMode.artDeco.isArtDeco)
        XCTAssertFalse(AppThemeMode.artDeco.isEightBit)
        XCTAssertFalse(AppThemeMode.artDeco.isPitWall)
        XCTAssertFalse(AppThemeMode.artDeco.isSolarpunk)

        // Parsing flexível e Codable round-trip para os 7 temas
        XCTAssertEqual(AppThemeMode.parse(from: "artDeco"), .artDeco)
        XCTAssertEqual(AppThemeMode.parse(from: "art_deco"), .artDeco)
        XCTAssertEqual(AppThemeMode.parse(from: "art-deco"), .artDeco)
        XCTAssertEqual(AppThemeMode.parse(from: "art déco 1920"), .artDeco)
        XCTAssertEqual(AppThemeMode.parse(from: "gatsby"), .artDeco)
        XCTAssertEqual(AppThemeMode.parse(from: "1920"), .artDeco)

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        for mode in AppThemeMode.allCases {
            let data = try encoder.encode(mode)
            XCTAssertEqual(try decoder.decode(AppThemeMode.self, from: data), mode)
        }

        let palette = ThemePalette.forMode(.artDeco)
        XCTAssertTrue(palette.isArtDeco)
        XCTAssertEqual(palette.backgroundHex, 0x09090C)
        XCTAssertEqual(palette.surfaceHex, 0x121319)
        XCTAssertEqual(palette.surfaceElevatedHex, 0x1A1C25)
        XCTAssertFalse(palette.usesStepChartInterpolation)

        // Valida geometria da moldura escalonada Art Déco (`ArtDecoSteppedRectangle`)
        let rect = CGRect(x: 0, y: 0, width: 160, height: 80)
        let steppedPath = ArtDecoSteppedRectangle(step: 7).path(in: rect)
        XCTAssertFalse(steppedPath.isEmpty)
        let insetPath = ArtDecoSteppedRectangle(step: 7).inset(by: 3).path(in: rect)
        XCTAssertFalse(insetPath.isEmpty)
    }

    // MARK: - 2. ThemeAssetResolver (Roteamento, Interpolação Suave, Rótulos & Scrim Calibrado)

    func testThemeAssetResolverArtDecoRoutingAndInterpolationRules() {
        let artDeco = ThemeAssetResolver(mode: .artDeco)
        let solarpunk = ThemeAssetResolver(mode: .solarpunk)
        let pitWall = ThemeAssetResolver(mode: .pitWall)
        let eightBit = ThemeAssetResolver(mode: .eightBit)
        let megaDark = ThemeAssetResolver(mode: .megaDark)

        // Renderização suave (.interpolation(.high)) para .artDeco, .solarpunk e .pitWall; pixel para .eightBit/base
        XCTAssertFalse(artDeco.usesPixelInterpolation)
        XCTAssertTrue(artDeco.usesThemedRasterIcons)
        XCTAssertFalse(solarpunk.usesPixelInterpolation)
        XCTAssertFalse(pitWall.usesPixelInterpolation)
        XCTAssertTrue(eightBit.usesPixelInterpolation)
        XCTAssertTrue(megaDark.usesPixelInterpolation)

        // Stress characters, medalhões, cenários e rótulos serifados Art Déco
        XCTAssertEqual(artDeco.stressCharacterAsset(for: .great), "ad_stress_char_great")
        XCTAssertEqual(artDeco.stressCharacterAsset(for: .normal), "ad_stress_char_normal")
        XCTAssertEqual(artDeco.stressCharacterAsset(for: .payAttention), "ad_stress_char_pay_attention")
        XCTAssertEqual(artDeco.stressCharacterAsset(for: .overload), "ad_stress_char_overload")

        XCTAssertEqual(artDeco.stressFaceAsset(for: .low), "ad_stress_face_low")
        XCTAssertEqual(artDeco.stressFaceAsset(for: .normal), "ad_stress_face_normal")
        XCTAssertEqual(artDeco.stressFaceAsset(for: .high), "ad_stress_face_high")

        XCTAssertEqual(artDeco.stressBackgroundAsset(for: .great), "ad_stress_bg_great")
        XCTAssertEqual(artDeco.stressBackgroundAsset(for: .normal), "ad_stress_bg_normal")
        XCTAssertEqual(artDeco.stressBackgroundAsset(for: .payAttention), "ad_stress_bg_pay_attention")
        XCTAssertEqual(artDeco.stressBackgroundAsset(for: .overload), "ad_stress_bg_overload")

        XCTAssertEqual(artDeco.stressZoneSubtitle(for: .great), "ESPLENDOR // GREAT")
        XCTAssertEqual(artDeco.stressZoneSubtitle(for: .normal), "HARMONIA // NORMAL")
        XCTAssertEqual(artDeco.stressZoneSubtitle(for: .payAttention), "ATENÇÃO // PAY ATTENTION")
        XCTAssertEqual(artDeco.stressZoneSubtitle(for: .overload), "SOBRECARGA // OVERLOAD")

        // Activity Coach & Clube Atlético 1920
        XCTAssertEqual(artDeco.activityCoachAsset, "ad_activity_coach")
        XCTAssertEqual(artDeco.activityBackgroundAsset, "ad_activity_bg")
        XCTAssertEqual(artDeco.stressBackgroundBlurRadius, 0.4, accuracy: 0.01)

        // Scrim calibrado por cenário
        for zone in StressZone.allCases {
            let scrim = artDeco.stressBackgroundScrim(for: zone, isLight: false)
            XCTAssertGreaterThan(scrim, 0.35)
            XCTAssertLessThan(scrim, 0.70)
        }

        // Ícones Art Déco resolvidos para todas as chaves lógicas
        for key in VitalIconKey.allCases {
            let adIcon = artDeco.iconAsset(for: key)
            XCTAssertNotNil(adIcon, "Art Déco 1920 deve resolver ícone para \(key.rawValue)")
            XCTAssertTrue(adIcon?.hasPrefix("ad_icon_") ?? false)
            XCTAssertNil(megaDark.iconAsset(for: key), "Temas padrão devem preservar SF Symbols")
        }
    }

    // MARK: - 3. Todos os 25 Assets de ArtDecoTheme no Bundle

    func testAllTwentyFiveArtDecoAssetsExistInBundle() {
        let appBundle = Bundle(for: AppState.self)

        let expectedAssetNames: [String] = [
            // 4 Autômatos Dourados de Stress
            "ad_stress_char_great",
            "ad_stress_char_normal",
            "ad_stress_char_pay_attention",
            "ad_stress_char_overload",
            // 3 Medalhões Esmaltados de Stress
            "ad_stress_face_low",
            "ad_stress_face_normal",
            "ad_stress_face_high",
            // 4 Cenários Dinâmicos 1920 de Stress
            "ad_stress_bg_great",
            "ad_stress_bg_normal",
            "ad_stress_bg_pay_attention",
            "ad_stress_bg_overload",
            // 2 Palco Activity (Treinador + Clube Atlético 1920)
            "ad_activity_coach",
            "ad_activity_bg",
            // 12 Ícones UI Art Déco
            "ad_icon_heart",
            "ad_icon_energy",
            "ad_icon_sleep",
            "ad_icon_lungs",
            "ad_icon_hrv",
            "ad_icon_temp",
            "ad_icon_spo2",
            "ad_icon_flame",
            "ad_icon_timer",
            "ad_icon_goal",
            "ad_icon_dna",
            "ad_icon_ai"
        ]

        XCTAssertEqual(expectedAssetNames.count, 25)
        XCTAssertEqual(Set(ArtDecoAsset.allCases.map(\.rawValue)), Set(expectedAssetNames))

        for name in expectedAssetNames {
            let image = UIImage(named: name, in: appBundle, compatibleWith: nil)
                ?? UIImage(named: name, in: .main, compatibleWith: nil)
            XCTAssertNotNil(image, "Asset Art Déco '\(name)' ausente em Assets.xcassets/ArtDecoTheme")
            if let image {
                XCTAssertGreaterThan(image.size.width, 0, "Largura inválida em '\(name)'")
                XCTAssertGreaterThan(image.size.height, 0, "Altura inválida em '\(name)'")
            }
        }

        // Verifica transparência real nos recortes RGBA (autômatos, medalhões, treinador, ícones)
        for alphaAsset in ["ad_stress_char_great", "ad_stress_char_overload", "ad_stress_face_low", "ad_activity_coach", "ad_icon_goal", "ad_icon_dna"] {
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

    // MARK: - 4. Launch Argument & WatchSyncSnapshot < 32 KB para TODOS os 7 Temas

    @MainActor
    func testArtDecoLaunchArgumentAndActivitySync() {
        let suiteName = "VitalPulse.ArtDecoTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Falha ao criar UserDefaults isolado")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseArtDecoTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let state = AppState(
            persistence: AppPersistence(defaults: defaults),
            summaryCache: DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("cache", isDirectory: true)),
            journalStore: JournalStore(baseURL: tempDir.appendingPathComponent("journal", isDirectory: true)),
            defaults: defaults,
            arguments: ["-useMockData", "-appTheme", "artDeco"]
        )
        XCTAssertEqual(state.selectedTheme, .artDeco)
        XCTAssertEqual(state.themePalette.mode, .artDeco)
        XCTAssertEqual(state.selectedActivityPeriod, .days7)
    }

    func testWatchSyncSnapshotUnder32KBForAllSevenThemesAndArtDecoFlags() throws {
        for mode in AppThemeMode.allCases {
            let snapshot = WatchSyncSnapshot.mockSample(for: Date())
                .applyingTheme(mode.rawValue)

            XCTAssertEqual(snapshot.themeAccentModeRaw, mode.rawValue)
            XCTAssertEqual(snapshot.isArtDecoTheme, mode == .artDeco)
            XCTAssertEqual(snapshot.isSolarpunkTheme, mode == .solarpunk)
            XCTAssertEqual(snapshot.isPitWallTheme, mode == .pitWall)
            XCTAssertEqual(snapshot.isEightBitTheme, mode == .eightBit)

            let data = try snapshot.encodedJSON()
            XCTAssertLessThan(
                data.count,
                32_768,
                "WatchSyncSnapshot do tema \(mode.rawValue) deve ficar estritamente abaixo de 32 KB"
            )

            let decoded = try WatchSyncSnapshot.decode(from: data)
            XCTAssertEqual(decoded.themeAccentModeRaw, mode.rawValue)
            XCTAssertEqual(decoded.isArtDecoTheme, mode == .artDeco)
        }

        // Retrocompatibilidade decodeIfPresent sem themeAccentModeRaw
        let baseData = try WatchSyncSnapshot.mockSample(for: Date()).applyingTheme("artDeco").encodedJSON()
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: baseData) as? [String: Any])
        json.removeValue(forKey: "themeAccentModeRaw")
        let legacyData = try JSONSerialization.data(withJSONObject: json)
        let decodedLegacy = try WatchSyncSnapshot.decode(from: legacyData)
        XCTAssertNil(decodedLegacy.themeAccentModeRaw)
        XCTAssertFalse(decodedLegacy.isArtDecoTheme)
    }
}
