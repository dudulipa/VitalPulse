import Foundation
import SwiftUI
import UIKit
import XCTest
@testable import VitalPulse

final class EightBitThemePart1Tests: XCTestCase {

    // MARK: - 1. 6 Casos de AppThemeMode e Retrocompatibilidade Codable/Parse

    func testFourThemeModesCodableAndBackwardCompatibleParsing() throws {
        XCTAssertEqual(AppThemeMode.allCases.count, 8)
        XCTAssertEqual(AppThemeMode.allCases, [.light, .darkGray, .megaDark, .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf])

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        for mode in AppThemeMode.allCases {
            let data = try encoder.encode(mode)
            let decoded = try decoder.decode(AppThemeMode.self, from: data)
            XCTAssertEqual(decoded, mode)
        }

        // Retrocompatibilidade com rawValues legados salvos em versões anteriores
        XCTAssertEqual(try decoder.decode(AppThemeMode.self, from: Data("\"light\"".utf8)), .light)
        XCTAssertEqual(try decoder.decode(AppThemeMode.self, from: Data("\"darkGray\"".utf8)), .darkGray)
        XCTAssertEqual(try decoder.decode(AppThemeMode.self, from: Data("\"megaDark\"".utf8)), .megaDark)
        XCTAssertEqual(try decoder.decode(AppThemeMode.self, from: Data("\"eightBit\"".utf8)), .eightBit)

        // Parsing flexível para argumentos de lançamento e aliases
        XCTAssertEqual(AppThemeMode.parse(from: "eightBit"), .eightBit)
        XCTAssertEqual(AppThemeMode.parse(from: "8-bit"), .eightBit)
        XCTAssertEqual(AppThemeMode.parse(from: "8bit"), .eightBit)
        XCTAssertEqual(AppThemeMode.parse(from: "8_bit"), .eightBit)
        XCTAssertEqual(AppThemeMode.parse(from: "light"), .light)
        XCTAssertEqual(AppThemeMode.parse(from: "darkGray"), .darkGray)
        XCTAssertEqual(AppThemeMode.parse(from: "megaDark"), .megaDark)
        XCTAssertNil(AppThemeMode.parse(from: "unknown_theme"))

        XCTAssertTrue(AppThemeMode.eightBit.isEightBit)
        XCTAssertTrue(AppThemeMode.eightBit.isDark)
        XCTAssertFalse(AppThemeMode.light.isEightBit)
        XCTAssertFalse(AppThemeMode.darkGray.isEightBit)
        XCTAssertFalse(AppThemeMode.megaDark.isEightBit)
    }

    // MARK: - 2. Paleta Dark RPG & Raios Adaptativos

    func testEightBitPaletteAnchorsHardShadowAndRadii() {
        let palette = ThemePalette.forMode(.eightBit)

        XCTAssertTrue(palette.isEightBit)
        XCTAssertEqual(palette.backgroundHex, 0x121521)
        XCTAssertEqual(palette.surfaceHex, 0x1C2233)
        XCTAssertEqual(palette.surfaceElevatedHex, 0x252D44)

        // Sombra dura deslocada sem blur (x: 3, y: 3, radius: 0)
        XCTAssertEqual(palette.cardShadow.radius, 0)
        XCTAssertEqual(palette.cardShadow.x, 3)
        XCTAssertEqual(palette.cardShadow.y, 3)

        // Raios zerados apenas no tema .eightBit; preservados nos outros 3 temas
        XCTAssertEqual(VitalTheme.Radii.innerCard(for: .eightBit), 0)
        XCTAssertEqual(VitalTheme.Radii.outerSection(for: .eightBit), 0)
        XCTAssertEqual(VitalTheme.Radii.nestedTile(for: .eightBit), 0)
        XCTAssertEqual(VitalTheme.Radii.pill(for: .eightBit), 0)

        for classic in [AppThemeMode.light, .darkGray, .megaDark] {
            XCTAssertEqual(VitalTheme.Radii.innerCard(for: classic), VitalTheme.Radii.innerCard)
            XCTAssertEqual(VitalTheme.Radii.outerSection(for: classic), VitalTheme.Radii.outerSection)
            XCTAssertEqual(VitalTheme.Radii.nestedTile(for: classic), VitalTheme.Radii.nestedTile)
            XCTAssertEqual(VitalTheme.Radii.pill(for: classic), VitalTheme.Radii.pill)
        }
    }

    // MARK: - 3. Existência dos 24 Assets Pixel Art no Bundle (`PixelTheme`)

    func testAllTwentyFourPixelThemeAssetsExistInBundle() {
        let appBundle = Bundle(for: AppState.self)

        let expectedAssetNames: [String] = [
            // 16 Ícones UI
            "px_icon_heart",
            "px_icon_battery",
            "px_icon_sleep",
            "px_icon_lungs",
            "px_icon_hrv",
            "px_icon_temp",
            "px_icon_spo2",
            "px_icon_flame",
            "px_icon_dumbbell",
            "px_icon_steps",
            "px_icon_timer",
            "px_icon_trophy",
            "px_icon_dna",
            "px_icon_hourglass",
            "px_icon_vial",
            "px_icon_ai",
            // 4 Ícones do Dock
            "px_tab_home",
            "px_tab_biology",
            "px_tab_stress",
            "px_tab_activity",
            // 4 Sprites de Estado
            "px_state_mascot",
            "px_state_empty",
            "px_state_loading",
            "px_app_icon_candidate"
        ]

        XCTAssertEqual(expectedAssetNames.count, 24)
        XCTAssertEqual(Set(PixelAsset.allCases.map(\.rawValue)), Set(expectedAssetNames))

        for name in expectedAssetNames {
            let image = UIImage(named: name, in: appBundle, compatibleWith: nil)
                ?? UIImage(named: name, in: .main, compatibleWith: nil)
            XCTAssertNotNil(image, "Asset 8-Bit '\(name)' ausente no catálogo Assets.xcassets/PixelTheme")
            if let image {
                XCTAssertGreaterThan(image.size.width, 0, "Largura inválida em '\(name)'")
                XCTAssertEqual(
                    image.size.width,
                    image.size.height,
                    accuracy: 1.0,
                    "Canvas quadrado esperado em '\(name)'"
                )
            }
        }
    }

    // MARK: - 4. Tipografia Adaptativa (Silkscreen para títulos/heros, padrão legível para corpo)

    func testAdaptiveTypographySeparatesPixelRolesFromLegibleBodyRoles() {
        // Verifica que todos os papéis retornam fontes válidas nos 4 temas
        let roles: [Theme.Typography.AdaptiveRole] = [
            .screenTitle, .screenGreeting, .sectionTitle, .sectionHeader,
            .cardTitle, .dateHeader, .heroGiantNumber, .metricHero,
            .metricValue, .compactMetricValue, .ringValue, .badge,
            .subheadline, .body, .caption, .microLabel, .microBold, .mono
        ]
        for mode in AppThemeMode.allCases {
            for role in roles {
                _ = Theme.Typography.font(role, for: mode)
            }
        }

        // Papéis de texto longo/legibilidade permanecem idênticos entre .megaDark e .eightBit
        XCTAssertEqual(
            Theme.Typography.font(.body, for: .eightBit),
            Theme.Typography.font(.body, for: .megaDark)
        )
        XCTAssertEqual(
            Theme.Typography.font(.subheadline, for: .eightBit),
            Theme.Typography.font(.subheadline, for: .megaDark)
        )
        XCTAssertEqual(
            Theme.Typography.font(.caption, for: .eightBit),
            Theme.Typography.font(.caption, for: .megaDark)
        )
        XCTAssertEqual(
            Theme.Typography.font(.microLabel, for: .eightBit),
            Theme.Typography.font(.microLabel, for: .megaDark)
        )

        // Papéis hero/título diferem no tema .eightBit (usam Silkscreen)
        XCTAssertNotEqual(
            Theme.Typography.font(.screenTitle, for: .eightBit),
            Theme.Typography.font(.screenTitle, for: .megaDark)
        )
        XCTAssertNotEqual(
            Theme.Typography.font(.heroGiantNumber, for: .eightBit),
            Theme.Typography.font(.heroGiantNumber, for: .megaDark)
        )
        XCTAssertNotEqual(
            Theme.Typography.font(.metricValue, for: .eightBit),
            Theme.Typography.font(.metricValue, for: .megaDark)
        )
    }
}
