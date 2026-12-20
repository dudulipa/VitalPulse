import Foundation
import SwiftUI
import XCTest
@testable import VitalPulse

final class ThemeModeTests: XCTestCase {

    // MARK: - 1. Persistência de AppThemeMode e Launch Argument (-appTheme)

    @MainActor
    func testThemeModePersistenceAndLaunchArgumentOverride() {
        let suiteName = "VitalPulse.ThemeModeTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Falha ao criar UserDefaults isolado para teste")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseThemeTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        func makeAppState(arguments: [String] = []) -> AppState {
            AppState(
                persistence: AppPersistence(defaults: defaults),
                summaryCache: DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("cache", isDirectory: true)),
                journalStore: JournalStore(baseURL: tempDir.appendingPathComponent("journal", isDirectory: true)),
                defaults: defaults,
                arguments: arguments
            )
        }

        // 1. Instalação limpa faz fallback seguro para .megaDark
        let initial = makeAppState()
        XCTAssertEqual(initial.selectedTheme, .megaDark)

        // 2. Persistência de cada um dos 7 temas entre instâncias de AppState
        XCTAssertEqual(AppThemeMode.allCases, [.light, .darkGray, .megaDark, .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf])
        for mode in AppThemeMode.allCases {
            initial.selectedTheme = mode
            XCTAssertEqual(defaults.string(forKey: AppState.themeModeDefaultsKey), mode.rawValue)

            let reloaded = makeAppState()
            XCTAssertEqual(reloaded.selectedTheme, mode, "Tema \(mode.rawValue) deve persistir após reinício")
            XCTAssertEqual(reloaded.themePalette.mode, mode)
        }

        // 3. Valor corrompido no UserDefaults não quebra e faz fallback seguro
        defaults.set("invalid_theme_value", forKey: AppState.themeModeDefaultsKey)
        let recovered = makeAppState()
        XCTAssertEqual(recovered.selectedTheme, .megaDark)

        // 4. Launch argument -appTheme sobrepõe preferência salva para captura de screenshots no CI
        defaults.set(AppThemeMode.light.rawValue, forKey: AppState.themeModeDefaultsKey)
        let forcedDarkGray = makeAppState(arguments: ["-useMockData", "-appTheme", "darkGray"])
        XCTAssertEqual(forcedDarkGray.selectedTheme, .darkGray)

        let forcedMegaDark = makeAppState(arguments: ["-useMockData", "-appTheme", "megaDark"])
        XCTAssertEqual(forcedMegaDark.selectedTheme, .megaDark)

        let forcedLight = makeAppState(arguments: ["-useMockData", "-appTheme", "light"])
        XCTAssertEqual(forcedLight.selectedTheme, .light)

        let forcedEightBit = makeAppState(arguments: ["-useMockData", "-appTheme", "eightBit"])
        XCTAssertEqual(forcedEightBit.selectedTheme, .eightBit)
        XCTAssertEqual(forcedEightBit.themePalette.mode, .eightBit)

        let forcedPitWall = makeAppState(arguments: ["-useMockData", "-appTheme", "pitWall"])
        XCTAssertEqual(forcedPitWall.selectedTheme, .pitWall)
        XCTAssertEqual(forcedPitWall.themePalette.mode, .pitWall)

        let forcedSolarpunk = makeAppState(arguments: ["-useMockData", "-appTheme", "solarpunk"])
        XCTAssertEqual(forcedSolarpunk.selectedTheme, .solarpunk)
        XCTAssertEqual(forcedSolarpunk.themePalette.mode, .solarpunk)

        let forcedArtDeco = makeAppState(arguments: ["-useMockData", "-appTheme", "artDeco"])
        XCTAssertEqual(forcedArtDeco.selectedTheme, .artDeco)
        XCTAssertEqual(forcedArtDeco.themePalette.mode, .artDeco)
    }

    // MARK: - 2. Diferença real entre as 7 paletas (Clássicos + Signature Skins)

    func testThreeThemePalettesHaveDistinctBackgroundsSurfacesAndLuminanceOrder() {
        let light = ThemePalette.forMode(.light)
        let darkGray = ThemePalette.forMode(.darkGray)
        let megaDark = ThemePalette.forMode(.megaDark)
        let eightBit = ThemePalette.forMode(.eightBit)
        let pitWall = ThemePalette.forMode(.pitWall)
        let solarpunk = ThemePalette.forMode(.solarpunk)
        let artDeco = ThemePalette.forMode(.artDeco)

        // Paletas completas devem ser distintas entre si
        XCTAssertNotEqual(light, darkGray)
        XCTAssertNotEqual(darkGray, megaDark)
        XCTAssertNotEqual(light, megaDark)
        XCTAssertNotEqual(eightBit, light)
        XCTAssertNotEqual(eightBit, darkGray)
        XCTAssertNotEqual(eightBit, megaDark)
        XCTAssertNotEqual(pitWall, light)
        XCTAssertNotEqual(pitWall, darkGray)
        XCTAssertNotEqual(pitWall, megaDark)
        XCTAssertNotEqual(pitWall, eightBit)
        XCTAssertNotEqual(solarpunk, light)
        XCTAssertNotEqual(solarpunk, darkGray)
        XCTAssertNotEqual(solarpunk, megaDark)
        XCTAssertNotEqual(solarpunk, eightBit)
        XCTAssertNotEqual(solarpunk, pitWall)
        XCTAssertNotEqual(artDeco, light)
        XCTAssertNotEqual(artDeco, darkGray)
        XCTAssertNotEqual(artDeco, megaDark)
        XCTAssertNotEqual(artDeco, eightBit)
        XCTAssertNotEqual(artDeco, pitWall)
        XCTAssertNotEqual(artDeco, solarpunk)

        // ColorScheme nativo do iOS
        XCTAssertEqual(AppThemeMode.light.preferredColorScheme, .light)
        XCTAssertEqual(AppThemeMode.darkGray.preferredColorScheme, .dark)
        XCTAssertEqual(AppThemeMode.megaDark.preferredColorScheme, .dark)
        XCTAssertEqual(AppThemeMode.eightBit.preferredColorScheme, .dark)
        XCTAssertEqual(AppThemeMode.pitWall.preferredColorScheme, .dark)
        XCTAssertEqual(AppThemeMode.solarpunk.preferredColorScheme, .dark)
        XCTAssertEqual(AppThemeMode.artDeco.preferredColorScheme, .dark)

        // Fundos e superfícies devem ser genuinamente distintos entre Escuro (grafite) e Mega Escuro (preto profundo)
        XCTAssertNotEqual(darkGray.backgroundHex, megaDark.backgroundHex)
        XCTAssertNotEqual(darkGray.surfaceHex, megaDark.surfaceHex)
        XCTAssertNotEqual(darkGray.surfaceElevatedHex, megaDark.surfaceElevatedHex)
        XCTAssertNotEqual(darkGray.outerSectionHex, megaDark.outerSectionHex)
        XCTAssertNotEqual(darkGray.background, megaDark.background)
        XCTAssertNotEqual(darkGray.surface, megaDark.surface)

        // Diferença em relação ao Claro
        XCTAssertNotEqual(light.backgroundHex, darkGray.backgroundHex)
        XCTAssertNotEqual(light.surfaceHex, darkGray.surfaceHex)
        XCTAssertNotEqual(light.background, darkGray.background)

        // Ordenação física de luminância: Claro > Escuro (cinza grafite) > Mega Escuro (preto profundo)
        XCTAssertGreaterThan(Self.relativeLuminance(light.backgroundHex), Self.relativeLuminance(darkGray.backgroundHex))
        XCTAssertGreaterThan(Self.relativeLuminance(darkGray.backgroundHex), Self.relativeLuminance(megaDark.backgroundHex))
        XCTAssertGreaterThan(Self.relativeLuminance(darkGray.surfaceHex), Self.relativeLuminance(megaDark.surfaceHex))

        // Separação clara entre card e fundo em cada tema escuro
        XCTAssertGreaterThan(Self.relativeLuminance(darkGray.surfaceHex), Self.relativeLuminance(darkGray.backgroundHex))
        XCTAssertGreaterThan(Self.relativeLuminance(megaDark.surfaceHex), Self.relativeLuminance(megaDark.backgroundHex))
        XCTAssertGreaterThan(Self.relativeLuminance(eightBit.surfaceHex), Self.relativeLuminance(eightBit.backgroundHex))
        XCTAssertGreaterThan(Self.relativeLuminance(pitWall.surfaceHex), Self.relativeLuminance(pitWall.backgroundHex))
        XCTAssertGreaterThan(Self.relativeLuminance(solarpunk.surfaceHex), Self.relativeLuminance(solarpunk.backgroundHex))
        XCTAssertGreaterThan(Self.relativeLuminance(artDeco.surfaceHex), Self.relativeLuminance(artDeco.backgroundHex))

        // Títulos oficiais em português
        XCTAssertEqual(AppThemeMode.light.title, "Claro")
        XCTAssertEqual(AppThemeMode.darkGray.title, "Escuro")
        XCTAssertEqual(AppThemeMode.megaDark.title, "Mega Escuro")
        XCTAssertEqual(AppThemeMode.eightBit.title, "8-Bit")
        XCTAssertEqual(AppThemeMode.pitWall.title, "Pit Wall F1")
        XCTAssertEqual(AppThemeMode.solarpunk.title, "Solarpunk")
        XCTAssertEqual(AppThemeMode.artDeco.title, "Art Déco 1920")

        // Helpers editoriais da tela Biology presentes e determinísticos nos 7 temas
        for palette in [light, darkGray, megaDark, eightBit, pitWall, solarpunk, artDeco] {
            for delta in [-3.5, 0.0, 2.5] {
                _ = palette.biologySculpturalArcGradient(for: delta)
                _ = palette.biologyHeroNumberGradient(for: delta)
                _ = palette.biologyTopAmbientColor(for: delta)
            }
        }
    }

    private static func relativeLuminance(_ hex: UInt32) -> Double {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    // MARK: - Desfoque dos cenários de fundo (Stress & Activity)

    func testStageBackgroundBlurIsCalibratedPerTheme() {
        XCTAssertEqual(AppThemeMode.allCases.count, 8)
        let soft: Set<AppThemeMode> = [.light, .darkGray, .megaDark, .eightBit]
        for mode in AppThemeMode.allCases {
            let resolver = ThemeAssetResolver(mode: mode)
            let expected: CGFloat = soft.contains(mode) ? 1.1 : 0.4
            XCTAssertEqual(resolver.stressBackgroundBlurRadius, expected, accuracy: 0.001, "\(mode)")
            XCTAssertEqual(resolver.activityBackgroundBlurRadius, expected, accuracy: 0.001, "\(mode)")
        }
    }
}
