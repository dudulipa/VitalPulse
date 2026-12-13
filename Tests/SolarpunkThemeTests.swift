import Foundation
import SwiftUI
import UIKit
import XCTest
@testable import VitalPulse

final class SolarpunkThemeTests: XCTestCase {

    // MARK: - 1. Os 6 Temas, Parsing & Paleta Solarpunk Bio-Lab

    func testSolarpunkThemeModeParsingAndPaletteAnchors() throws {
        XCTAssertEqual(AppThemeMode.allCases, [.light, .darkGray, .megaDark, .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf])
        XCTAssertEqual(AppThemeMode.solarpunk.title, "Solarpunk")
        XCTAssertEqual(AppThemeMode.solarpunk.preferredColorScheme, .dark)
        XCTAssertTrue(AppThemeMode.solarpunk.isDark)
        XCTAssertTrue(AppThemeMode.solarpunk.isSolarpunk)
        XCTAssertFalse(AppThemeMode.solarpunk.isEightBit)
        XCTAssertFalse(AppThemeMode.solarpunk.isPitWall)

        // Parsing flexível e Codable
        XCTAssertEqual(AppThemeMode.parse(from: "solarpunk"), .solarpunk)
        XCTAssertEqual(AppThemeMode.parse(from: "solar_punk"), .solarpunk)
        XCTAssertEqual(AppThemeMode.parse(from: "solar-punk"), .solarpunk)
        XCTAssertEqual(AppThemeMode.parse(from: "terrario"), .solarpunk)
        XCTAssertEqual(AppThemeMode.parse(from: "biolab"), .solarpunk)

        let data = try JSONEncoder().encode(AppThemeMode.solarpunk)
        XCTAssertEqual(try JSONDecoder().decode(AppThemeMode.self, from: data), .solarpunk)

        let palette = ThemePalette.forMode(.solarpunk)
        XCTAssertTrue(palette.isSolarpunk)
        XCTAssertEqual(palette.backgroundHex, 0x0B1712)
        XCTAssertEqual(palette.surfaceHex, 0x13241C)
        XCTAssertEqual(palette.surfaceElevatedHex, 0x1A3126)
        XCTAssertFalse(palette.usesStepChartInterpolation)
    }

    // MARK: - 2. ThemeAssetResolver (Roteamento, Interpolação Suave, Rótulos & Scrim Calibrado)

    func testThemeAssetResolverSolarpunkRoutingAndInterpolationRules() {
        let solarpunk = ThemeAssetResolver(mode: .solarpunk)
        let eightBit = ThemeAssetResolver(mode: .eightBit)
        let pitWall = ThemeAssetResolver(mode: .pitWall)
        let megaDark = ThemeAssetResolver(mode: .megaDark)

        // Renderização suave (.interpolation(.high)) para .solarpunk e .pitWall; pixel para .eightBit/base
        XCTAssertFalse(solarpunk.usesPixelInterpolation)
        XCTAssertTrue(solarpunk.usesThemedRasterIcons)
        XCTAssertFalse(pitWall.usesPixelInterpolation)
        XCTAssertTrue(eightBit.usesPixelInterpolation)
        XCTAssertTrue(megaDark.usesPixelInterpolation)

        // Stress characters, faces, backgrounds e rótulos orgânicos Solarpunk
        XCTAssertEqual(solarpunk.stressCharacterAsset(for: .great), "sp_stress_char_great")
        XCTAssertEqual(solarpunk.stressCharacterAsset(for: .normal), "sp_stress_char_normal")
        XCTAssertEqual(solarpunk.stressCharacterAsset(for: .payAttention), "sp_stress_char_pay_attention")
        XCTAssertEqual(solarpunk.stressCharacterAsset(for: .overload), "sp_stress_char_overload")

        XCTAssertEqual(solarpunk.stressFaceAsset(for: .low), "sp_stress_face_low")
        XCTAssertEqual(solarpunk.stressFaceAsset(for: .normal), "sp_stress_face_normal")
        XCTAssertEqual(solarpunk.stressFaceAsset(for: .high), "sp_stress_face_high")

        XCTAssertEqual(solarpunk.stressBackgroundAsset(for: .great), "sp_stress_bg_great")
        XCTAssertEqual(solarpunk.stressBackgroundAsset(for: .normal), "sp_stress_bg_normal")
        XCTAssertEqual(solarpunk.stressBackgroundAsset(for: .payAttention), "sp_stress_bg_pay_attention")
        XCTAssertEqual(solarpunk.stressBackgroundAsset(for: .overload), "sp_stress_bg_overload")

        XCTAssertEqual(solarpunk.stressZoneSubtitle(for: .great), "FLORESCENDO // GREAT")
        XCTAssertEqual(solarpunk.stressZoneSubtitle(for: .normal), "EQUILÍBRIO // NORMAL")
        XCTAssertEqual(solarpunk.stressZoneSubtitle(for: .payAttention), "ESTUFA QUENTE // PAY ATTENTION")
        XCTAssertEqual(solarpunk.stressZoneSubtitle(for: .overload), "VAPOR CRÍTICO // OVERLOAD")

        // Activity Bio-Coach & Academia Estufa
        XCTAssertEqual(solarpunk.activityCoachAsset, "sp_activity_coach")
        XCTAssertEqual(solarpunk.activityBackgroundAsset, "sp_activity_bg")
        XCTAssertEqual(solarpunk.stressBackgroundBlurRadius, 0.4, accuracy: 0.01)

        // Scrim calibrado especialmente para o cenário ensolarado GREAT
        let greatScrim = solarpunk.stressBackgroundScrim(for: .great, isLight: false)
        let normalScrim = solarpunk.stressBackgroundScrim(for: .normal, isLight: false)
        XCTAssertGreaterThan(greatScrim, normalScrim)
        for zone in StressZone.allCases {
            let scrim = solarpunk.stressBackgroundScrim(for: zone, isLight: false)
            XCTAssertGreaterThan(scrim, 0.35)
            XCTAssertLessThan(scrim, 0.75)
        }

        // Ícones Bio-Lab resolvidos para todas as chaves lógicas
        for key in VitalIconKey.allCases {
            let spIcon = solarpunk.iconAsset(for: key)
            XCTAssertNotNil(spIcon, "Solarpunk deve resolver ícone para \(key.rawValue)")
            XCTAssertTrue(spIcon?.hasPrefix("sp_icon_") ?? false)
            XCTAssertNil(megaDark.iconAsset(for: key), "Temas padrão devem preservar SF Symbols")
        }
    }

    // MARK: - 3. Todos os 25 Assets de SolarpunkTheme no Bundle

    func testAllTwentyFiveSolarpunkAssetsExistInBundle() {
        let appBundle = Bundle(for: AppState.self)

        let expectedAssetNames: [String] = [
            // 4 Espíritos Botânicos de Stress
            "sp_stress_char_great",
            "sp_stress_char_normal",
            "sp_stress_char_pay_attention",
            "sp_stress_char_overload",
            // 3 Carinhas Orbes Botânicos de Stress
            "sp_stress_face_low",
            "sp_stress_face_normal",
            "sp_stress_face_high",
            // 4 Cenários Dinâmicos de Estufa
            "sp_stress_bg_great",
            "sp_stress_bg_normal",
            "sp_stress_bg_pay_attention",
            "sp_stress_bg_overload",
            // 2 Palco Activity (Bio-Coach + Academia Estufa)
            "sp_activity_coach",
            "sp_activity_bg",
            // 12 Ícones UI Bio-Lab
            "sp_icon_heart",
            "sp_icon_energy",
            "sp_icon_sleep",
            "sp_icon_lungs",
            "sp_icon_hrv",
            "sp_icon_temp",
            "sp_icon_spo2",
            "sp_icon_flame",
            "sp_icon_timer",
            "sp_icon_goal",
            "sp_icon_dna",
            "sp_icon_ai"
        ]

        XCTAssertEqual(expectedAssetNames.count, 25)
        XCTAssertEqual(Set(SolarpunkAsset.allCases.map(\.rawValue)), Set(expectedAssetNames))

        for name in expectedAssetNames {
            let image = UIImage(named: name, in: appBundle, compatibleWith: nil)
                ?? UIImage(named: name, in: .main, compatibleWith: nil)
            XCTAssertNotNil(image, "Asset Solarpunk '\(name)' ausente em Assets.xcassets/SolarpunkTheme")
            if let image {
                XCTAssertGreaterThan(image.size.width, 0, "Largura inválida em '\(name)'")
                XCTAssertGreaterThan(image.size.height, 0, "Altura inválida em '\(name)'")
            }
        }

        // Verifica transparência real nos recortes RGBA (mascotes, carinhas, bio-coach, ícones)
        for alphaAsset in ["sp_stress_char_great", "sp_stress_char_overload", "sp_stress_face_low", "sp_activity_coach", "sp_icon_energy", "sp_icon_dna"] {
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

    // MARK: - 4. Launch Argument & WatchSyncSnapshot < 32 KB

    @MainActor
    func testSolarpunkLaunchArgumentAndActivitySync() {
        let suiteName = "VitalPulse.SolarpunkTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Falha ao criar UserDefaults isolado")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseSolarpunkTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let state = AppState(
            persistence: AppPersistence(defaults: defaults),
            summaryCache: DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("cache", isDirectory: true)),
            journalStore: JournalStore(baseURL: tempDir.appendingPathComponent("journal", isDirectory: true)),
            defaults: defaults,
            arguments: ["-useMockData", "-appTheme", "solarpunk"]
        )
        XCTAssertEqual(state.selectedTheme, .solarpunk)
        XCTAssertEqual(state.themePalette.mode, .solarpunk)
        XCTAssertEqual(state.selectedActivityPeriod, .days7)
    }

    func testWatchSyncSnapshotTransportsSolarpunkThemeUnderPayloadBudget() throws {
        let snapshot = WatchSyncSnapshot.mockSample(for: Date())
            .applyingTheme(AppThemeMode.solarpunk.rawValue)

        XCTAssertEqual(snapshot.themeAccentModeRaw, "solarpunk")
        XCTAssertTrue(snapshot.isSolarpunkTheme)
        XCTAssertFalse(snapshot.isPitWallTheme)
        XCTAssertFalse(snapshot.isEightBitTheme)

        let data = try snapshot.encodedJSON()
        XCTAssertLessThan(data.count, 32_768, "WatchSyncSnapshot deve ficar estritamente abaixo de 32 KB")

        let decoded = try WatchSyncSnapshot.decode(from: data)
        XCTAssertEqual(decoded.themeAccentModeRaw, "solarpunk")
        XCTAssertTrue(decoded.isSolarpunkTheme)

        // Retrocompatibilidade decodeIfPresent sem themeAccentModeRaw
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json.removeValue(forKey: "themeAccentModeRaw")
        let legacyData = try JSONSerialization.data(withJSONObject: json)
        let decodedLegacy = try WatchSyncSnapshot.decode(from: legacyData)
        XCTAssertNil(decodedLegacy.themeAccentModeRaw)
        XCTAssertFalse(decodedLegacy.isSolarpunkTheme)
    }
}
