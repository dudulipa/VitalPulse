import XCTest
@testable import VitalPulse

/// Cena viva: texto legível em toda combinação de tema e tela, e arte nítida nas telas atuais.
final class LiveSceneTests: XCTestCase {
    private let scenes: [LiveScene] = [.home, .biology, .activity, .stress(nil)]
        + StressMoodLevel.allCases.map { LiveScene.stress($0) }

    func testTextContrastInEveryThemeAndScene() {
        for mode in AppThemeMode.allCases {
            let palette = ThemePalette.forMode(mode)
            for tint in LiveTint.allCases {
                XCTAssertGreaterThan(contrast(ThemePalette.liveInkHex, tint.fillHex(for: mode)), 7, "bloco \(tint) em \(mode)")
            }
            for scene in scenes {
                let ground = scene.groundHex(for: mode)
                let card = palette.liveSurfaceHex(ground)
                XCTAssertGreaterThan(contrast(palette.liveSecondaryTextHex(ground), card), 4.5, "secundário em \(mode)/\(scene)")
                for tint in LiveTint.allCases {
                    XCTAssertGreaterThan(contrast(tint.inkHex(for: mode), card), 4.5, "\(tint) no card em \(mode)/\(scene)")
                }
                XCTAssertGreaterThan(contrast(scene.tint.inkHex(for: mode), ground), 4.5, "destaque no chão em \(mode)/\(scene)")
            }
        }
    }

    /// O tema dentro de cada view é uma referência: a paleta inteira copiada em cada uma estourava a pilha do iPhone.
    func testThemeStaysSmallInsideViews() {
        XCTAssertLessThanOrEqual(MemoryLayout<ActiveTheme>.size, 32)
    }

    /// O personagem é um detalhe do topo: cabe na metade da largura e em um quarto da altura da tela.
    func testCompanionsStaySmall() {
        for size in [LiveStageMetrics.coach, LiveStageMetrics.coachCompact, LiveStageMetrics.mood] {
            XCTAssertLessThan(size.width, 402 * 0.5)
            XCTAssertLessThan(size.height, 874 * 0.25)
        }
    }

    func testCompanionsAndSceneryAreSharpAtThreeTimesScale() throws {
        let bundle = Bundle(for: AppState.self)
        func pixels(_ name: String) throws -> CGSize {
            let image = try XCTUnwrap(UIImage(named: name, in: bundle, compatibleWith: nil), name)
            return CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        }
        for mode in AppThemeMode.allCases {
            let resolver = ThemeAssetResolver(mode: mode)
            let sceneries = [resolver.activityBackgroundAsset] + StressZone.allCases.map(resolver.stressBackgroundAsset(for:))
            for name in sceneries {
                XCTAssertGreaterThanOrEqual(try pixels(name).height, 2_100, name)
            }
            // O 8-Bit é pixel art ampliada sem suavizar: não precisa de mais pixels.
            guard !resolver.usesPixelInterpolation else { continue }
            XCTAssertGreaterThanOrEqual(try pixels(resolver.activityCoachAsset).height, 2_000, "\(mode)")
            for zone in StressZone.allCases {
                let name = resolver.stressCharacterAsset(for: zone)
                XCTAssertGreaterThanOrEqual(try pixels(name).height, 1_160, name)
            }
        }
    }

    private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let (light, dark) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
        return (light + 0.05) / (dark + 0.05)
    }

    private func luminance(_ hex: UInt32) -> Double {
        func channel(_ shift: UInt32) -> Double {
            let c = Double((hex >> shift) & 0xFF) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }
}
