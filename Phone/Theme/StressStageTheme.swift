import SwiftUI

/// Tokens semânticos do palco hero da aba Stress (cenários dinâmicos por zona), por tema.
extension ThemePalette {
    /// Escurecimento (temas escuros) ou véu claro (tema Claro) sobre o cenário, calibrado via `ThemeAssetResolver`.
    func stressStageScrim(for mood: StressMoodLevel) -> (color: Color, opacity: Double) {
        let opacity = assetResolver.stressBackgroundScrim(for: mood, isLight: mode == .light)
        switch mode {
        case .light:
            return (background, opacity)
        case .darkGray, .megaDark:
            return (.black, opacity)
        case .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf:
            return (background, opacity)
        }
    }

    /// Tint sutil na cor da zona sobre o cenário.
    func stressStageTintOpacity(for mood: StressMoodLevel) -> Double {
        let base: Double = switch mood {
        case .great: 0.08
        case .normal: 0.10
        case .payAttention: 0.10
        case .overload: 0.12
        }
        return mode == .light ? base * 0.7 : base
    }

    /// Intensidade da aura atrás do personagem.
    var stressAuraOpacity: Double {
        switch mode {
        case .light: return 0.24
        case .darkGray: return 0.34
        case .megaDark: return 0.40
        case .eightBit: return 0.28
        case .pitWall, .artDeco, .californiaSurf: return 0.30
        case .solarpunk: return 0.32
        }
    }

    /// Intensidade do brilho na cor da zona, no topo da tela de Stress.
    var stressAtmosphereOpacity: Double {
        switch mode {
        case .darkGray: return 0.27
        case .megaDark: return 0.32
        case .eightBit: return 0.16
        case .solarpunk: return 0.22
        case .light, .pitWall, .artDeco, .californiaSurf: return 0.20
        }
    }

    /// Reforço na base do palco, sob o rótulo / pílula / frase.
    var stressStageBaseVeil: Color {
        switch mode {
        case .light: return background.opacity(0.80)
        case .darkGray: return Color.black.opacity(0.34)
        case .megaDark: return Color.black.opacity(0.42)
        case .eightBit: return background.opacity(0.65)
        case .pitWall, .solarpunk, .artDeco, .californiaSurf: return background.opacity(0.90)
        }
    }

    /// Vinheta lateral / cantos.
    var stressStageEdgeVeil: Color {
        mode == .light ? background.opacity(0.42) : Color.black.opacity(0.46)
    }

    /// Spotlight central atrás do personagem.
    var stressStageSpotlight: Color {
        mode == .light ? Color.white.opacity(0.30) : Color.white.opacity(0.07)
    }

    /// Sombra de contato sob os pés do personagem.
    var stressStageContactShadow: Color {
        Color.black.opacity(mode == .light ? 0.30 : 0.42)
    }

}
