import Foundation
import UIKit
import XCTest
@testable import VitalPulse

final class StressRedesignTests: XCTestCase {

    // MARK: - 1. Mapeamento Unificado 0–100 (4 Bonequinhos + 3 Carinhas + Caso 58)

    func testUnifiedStressClassificationAllBandsAndScore58Consistency() {
        XCTAssertNil(StressAnalyticsEngine.classify(score: nil))

        // Faixas dos 4 bonequinhos (0–25, 26–50, 51–75, 76–100)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: -10)?.mood, .great)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 0)?.mood, .great)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 25)?.mood, .great)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 26)?.mood, .normal)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 50)?.mood, .normal)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 51)?.mood, .payAttention)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 75)?.mood, .payAttention)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 76)?.mood, .overload)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 100)?.mood, .overload)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 140)?.mood, .overload)

        // Faixas das 3 carinhas = mesmas fronteiras do mascote (0–25 LOW, 26–50 NORMAL, 51–100 HIGH)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 0)?.matrixLevel, .low)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 25)?.matrixLevel, .low)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 26)?.matrixLevel, .normal)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 50)?.matrixLevel, .normal)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 51)?.matrixLevel, .high)
        XCTAssertEqual(StressAnalyticsEngine.classify(score: 100)?.matrixLevel, .high)
        // Nenhum escore pode ficar "baixo/normal" na carinha e "Atenção/Sobrecarga" no mascote (ou vice-versa)
        for score in 0...100 {
            guard let mood = StressAnalyticsEngine.moodLevel(for: score) else {
                XCTFail("score \(score) sem humor"); continue
            }
            let level = StressAnalyticsEngine.matrixLevel(for: score)
            switch mood {
            case .great: XCTAssertEqual(level, .low, "score \(score)")
            case .normal: XCTAssertEqual(level, .normal, "score \(score)")
            case .payAttention, .overload: XCTAssertEqual(level, .high, "score \(score)")
            }
        }

        // Regressão crítica: escore 58 DEVE concordar 100% entre Bonequinho Hero e card "Atual"
        let score58 = StressAnalyticsEngine.classify(score: 58)
        XCTAssertNotNil(score58)
        XCTAssertEqual(score58?.score, 58)
        XCTAssertEqual(score58?.mood, .payAttention)
        XCTAssertEqual(score58?.mood, StressAnalyticsEngine.moodLevel(for: 58))
        XCTAssertEqual(score58?.mood.pixelTitle, "PAY ATTENTION")
        XCTAssertEqual(score58?.mood.spriteAssetName, "stress_char_pay_attention")

        // Verifica nomes de assets e títulos 8-bits em todos os casos
        XCTAssertEqual(StressMoodLevel.great.spriteAssetName, "stress_char_great")
        XCTAssertEqual(StressMoodLevel.normal.spriteAssetName, "stress_char_normal")
        XCTAssertEqual(StressMoodLevel.payAttention.spriteAssetName, "stress_char_pay_attention")
        XCTAssertEqual(StressMoodLevel.overload.spriteAssetName, "stress_char_overload")

        XCTAssertEqual(StressMatrixLevel.low.faceAssetName, "stress_face_low")
        XCTAssertEqual(StressMatrixLevel.normal.faceAssetName, "stress_face_normal")
        XCTAssertEqual(StressMatrixLevel.high.faceAssetName, "stress_face_high")

        XCTAssertEqual(StressMatrixLevel.low.pixelTitle, "LOW")
        XCTAssertEqual(StressMatrixLevel.normal.pixelTitle, "NORMAL")
        XCTAssertEqual(StressMatrixLevel.high.pixelTitle, "HIGH")
    }

    // MARK: - 2. Existência dos 7 Sprites Pixel Art no Catálogo de Assets

    func testAllSevenStressPixelArtSpritesExistInAssetCatalog() {
        let appBundle = Bundle(for: AppState.self)
        let expectedAssets: [String] = [
            "stress_char_great",
            "stress_char_normal",
            "stress_char_pay_attention",
            "stress_char_overload",
            "stress_face_low",
            "stress_face_normal",
            "stress_face_high"
        ]

        for name in expectedAssets {
            let image = UIImage(named: name, in: appBundle, compatibleWith: nil)
                ?? UIImage(named: name, in: .main, compatibleWith: nil)
            XCTAssertNotNil(image, "Asset de pixel art '\(name)' ausente no catálogo Assets.xcassets")
            if let image {
                XCTAssertGreaterThan(image.size.width, 0, "Largura inválida em '\(name)'")
                XCTAssertEqual(image.size.width, image.size.height, accuracy: 1.0, "Canvas quadrado esperado em '\(name)'")
            }
        }
    }

    // MARK: - 2b. Cenários Dinâmicos do Palco Hero (4 zonas → 4 `stress_bg_*`)

    func testStressStageBackgroundsMappedAndBundled() {
        let expected: [StressMoodLevel: String] = [
            .great: "stress_bg_great",
            .normal: "stress_bg_normal",
            .payAttention: "stress_bg_pay_attention",
            .overload: "stress_bg_overload"
        ]
        XCTAssertEqual(Set(StressMoodLevel.allCases.map(\.backgroundAssetName)).count, 4)

        let appBundle = Bundle(for: AppState.self)
        for mood in StressMoodLevel.allCases {
            XCTAssertEqual(mood.backgroundAssetName, expected[mood])
            // Escore representativo do `-stressMockZone` cai na própria faixa.
            XCTAssertEqual(StressAnalyticsEngine.classify(score: mood.mockRepresentativeScore)?.mood, mood)

            let name = mood.backgroundAssetName
            let image = UIImage(named: name, in: appBundle, compatibleWith: nil)
                ?? UIImage(named: name, in: .main, compatibleWith: nil)
            XCTAssertNotNil(image, "Cenário '\(name)' ausente no catálogo Assets.xcassets")
            if let image {
                XCTAssertGreaterThan(image.size.height, image.size.width, "Cenário '\(name)' deve ser retrato, para cobrir a tela em pé")
            }
        }
    }

    @MainActor
    func testStressMockZoneLaunchArgumentRequiresMockData() {
        let suiteName = "VitalPulse.StressMockZoneTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Falha ao criar UserDefaults isolado")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseStressZoneTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        func makeState(_ arguments: [String]) -> AppState {
            AppState(
                persistence: AppPersistence(defaults: defaults),
                summaryCache: DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("cache", isDirectory: true)),
                journalStore: JournalStore(baseURL: tempDir.appendingPathComponent("journal", isDirectory: true)),
                defaults: defaults,
                arguments: arguments
            )
        }

        XCTAssertEqual(makeState(["-useMockData", "-stressMockZone", "payAttention"]).stressMockZoneOverride, .payAttention)
        XCTAssertEqual(makeState(["-useMockData", "-stressMockZone", "great"]).stressMockZoneOverride, .great)
        XCTAssertNil(makeState(["-useMockData", "-stressMockZone", "bogus"]).stressMockZoneOverride)
        // Sem `-useMockData` o override nunca afeta dados reais.
        XCTAssertNil(makeState(["-stressMockZone", "overload"]).stressMockZoneOverride)
    }

    // MARK: - 3. Registro e Carregamento da Fonte 8-Bits (`UIAppFonts` + Bundle)

    func testEightBitFontRegisteredInInfoPlistAndBundled() {
        let appBundle = Bundle(for: AppState.self)
        let uiAppFonts = appBundle.object(forInfoDictionaryKey: "UIAppFonts") as? [String] ?? []

        for fontFile in PixelFont.bundledFileNames {
            XCTAssertTrue(
                uiAppFonts.contains(fontFile),
                "Fonte '\(fontFile)' deve estar registrada em UIAppFonts no Phone/Info.plist"
            )

            let baseName = (fontFile as NSString).deletingPathExtension
            let ext = (fontFile as NSString).pathExtension
            let url = appBundle.url(forResource: baseName, withExtension: ext)
                ?? appBundle.url(forResource: baseName, withExtension: ext, subdirectory: "Fonts")
                ?? appBundle.url(forResource: baseName, withExtension: ext, subdirectory: "Resources/Fonts")
            XCTAssertNotNil(url, "Arquivo de fonte '\(fontFile)' não encontrado no bundle VitalPulse")
        }

        XCTAssertTrue(
            PixelFont.isLoaded(bold: true),
            "Fonte 8-bits '\(PixelFont.boldPostScriptName)' deve carregar via UIFont(name:size:)"
        )
        XCTAssertTrue(
            PixelFont.isLoaded(bold: false),
            "Fonte 8-bits '\(PixelFont.regularPostScriptName)' deve carregar via UIFont(name:size:)"
        )
    }

    // MARK: - 4. Launch Argument de Scroll para Matriz de Stress

    @MainActor
    func testStressScrollToMatrixLaunchArgument() {
        let suiteName = "VitalPulse.StressRedesignTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Falha ao criar UserDefaults isolado")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseStressTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let state = AppState(
            persistence: AppPersistence(defaults: defaults),
            summaryCache: DailySummaryCache(baseDirectory: tempDir.appendingPathComponent("cache", isDirectory: true)),
            journalStore: JournalStore(baseURL: tempDir.appendingPathComponent("journal", isDirectory: true)),
            defaults: defaults,
            arguments: ["-useMockData", "-initialTab", "stress", "-appTheme", "megaDark", "-stressScrollToMatrix"]
        )

        XCTAssertEqual(state.selectedTab, .stress)
        XCTAssertEqual(state.selectedTheme, .megaDark)
        XCTAssertTrue(state.shouldScrollStressToMatrix)
    }
}
