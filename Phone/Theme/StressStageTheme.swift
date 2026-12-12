import SwiftUI

/// Tokens semânticos do palco hero da aba Stress (cenários dinâmicos por zona), por tema.
extension ThemePalette {
    /// Escurecimento (temas escuros) ou véu claro (tema Claro) sobre o cenário, calibrado pela luminância de cada cena.
    func stressStageScrim(for mood: StressMoodLevel) -> (color: Color, opacity: Double) {
        let darkBase: Double = switch mood {
        case .great: 0.56
        case .normal: 0.52
        case .payAttention: 0.46
        case .overload: 0.42
        }
        switch mode {
        case .light:
            let veil: Double = switch mood {
            case .great: 0.44
            case .normal: 0.36
            case .payAttention: 0.34
            case .overload: 0.30
            }
            return (background, veil)
        case .darkGray:
            return (.black, darkBase)
        case .megaDark:
            return (.black, min(darkBase + 0.06, 0.66))
        case .eightBit:
            return (background, min(darkBase + 0.08, 0.68))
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

    /// Reforço na base do palco, sob o rótulo / pílula / frase.
    var stressStageBaseVeil: Color {
        switch mode {
        case .light: return background.opacity(0.80)
        case .darkGray: return Color.black.opacity(0.34)
        case .megaDark: return Color.black.opacity(0.42)
        case .eightBit: return background.opacity(0.65)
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

    /// Sombra de contraste para os textos sobre o cenário.
    var stressStageTextShadow: Color {
        mode == .light ? Color.white.opacity(0.85) : Color.black.opacity(0.65)
    }
}
