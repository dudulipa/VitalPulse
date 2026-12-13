import SwiftUI

private func coachHex(_ value: UInt32, alpha: Double = 1.0) -> Color {
    Color(
        .sRGB,
        red: Double((value >> 16) & 0xFF) / 255.0,
        green: Double((value >> 8) & 0xFF) / 255.0,
        blue: Double(value & 0xFF) / 255.0,
        opacity: alpha
    )
}

/// Tokens semânticos do Palco do Coach e da aba Activity, derivados do modo do tema (Claro / Escuro / Mega Escuro).
extension ThemePalette {
    // MARK: Balão de fala pixelado (paleta exata do asset de referência)

    var coachBubbleOutline: Color { coachHex(0x000000) }
    var coachBubbleNavy: Color { coachHex(0x243456) }
    var coachBubbleRed: Color { coachHex(0xC82832) }

    var coachBubbleFill: Color {
        mode == .light ? coachHex(0xFDFDFE) : coachHex(0xF4F6FA)
    }

    var coachBubbleText: Color {
        mode == .light ? coachHex(0x1F2329) : coachHex(0x111418)
    }

    var coachBubbleSecondaryText: Color {
        coachHex(0x243456, alpha: 0.78)
    }

    // MARK: Cenário da academia

    var coachStageDimColor: Color {
        mode == .light ? coachHex(0x0B1220) : coachHex(0x000000)
    }

    var coachStageDimOpacity: Double {
        switch mode {
        case .light: return 0.30
        case .darkGray: return 0.52
        case .megaDark: return 0.62
        case .eightBit: return 0.62
        case .pitWall: return 0.52
        case .solarpunk: return 0.48
        case .artDeco: return 0.50
        case .californiaSurf: return 0.48
        }
    }

    /// Véu lateral: claro no tema Claro, escuro (vinheta) nos temas escuros.
    var coachStageEdgeVeil: Color {
        switch mode {
        case .light: return background.opacity(0.38)
        case .pitWall, .solarpunk, .artDeco, .californiaSurf: return background.opacity(0.78)
        default: return coachHex(0x000000, alpha: 0.42)
        }
    }

    var coachStageSpotlight: Color {
        if mode == .pitWall {
            return coachHex(0x00E5FF, alpha: 0.16)
        }
        if mode == .solarpunk {
            return coachHex(0xFBBF24, alpha: 0.22)
        }
        if mode == .artDeco {
            return coachHex(0xD4AF37, alpha: 0.22)
        }
        if mode == .californiaSurf {
            return coachHex(0xFF6B35, alpha: 0.22)
        }
        return coachHex(0xFFE9C2, alpha: mode == .light ? 0.22 : 0.16)
    }

    var coachRimGlow: Color {
        if mode == .pitWall {
            return coachHex(0x00E5FF, alpha: 0.65)
        }
        if mode == .solarpunk {
            return coachHex(0xFBBF24, alpha: 0.55)
        }
        if mode == .artDeco {
            return coachHex(0xD4AF37, alpha: 0.58)
        }
        if mode == .californiaSurf {
            return coachHex(0xF7B538, alpha: 0.55)
        }
        return mode == .light ? coachHex(0x34D399, alpha: 0.55) : coachHex(0x5EEAD4, alpha: 0.50)
    }

    var coachContactShadow: Color {
        coachHex(0x000000, alpha: 0.45)
    }

    // MARK: Lista de treinos

    func activitySportBadgeColor(for activityTypeCode: UInt) -> Color {
        let isLight = mode == .light
        switch activityTypeCode {
        case 50, 20: return isLight ? coachHex(0x5B5BD6) : coachHex(0xA5B4FC) // Musculação: roxo-índigo
        case 37: return isLight ? coachHex(0xEA580C) : coachHex(0xFB923C)     // Corrida: laranja
        case 13: return isLight ? coachHex(0x16A34A) : coachHex(0x4ADE80)     // Ciclismo: verde
        default: return isLight ? coachHex(0x0891B2) : coachHex(0x22D3EE)     // Outros: ciano
        }
    }

    var activityHeroCardSurface: Color {
        switch mode {
        case .light: return coachHex(0xFFFFFF, alpha: 0.86)
        case .darkGray: return coachHex(0xFFFFFF, alpha: 0.06)
        case .megaDark: return coachHex(0xFFFFFF, alpha: 0.05)
        case .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf: return surface
        }
    }

    var activityHeroCardStroke: Color {
        mode == .light ? coachHex(0x0F172A, alpha: 0.06) : coachHex(0xFFFFFF, alpha: 0.08)
    }

    var activityTertiaryText: Color {
        textSecondary.opacity(0.78)
    }

    var activityLiveDot: Color {
        mode == .light ? coachHex(0x16A34A) : coachHex(0x34D399)
    }

    var activityDemoDot: Color {
        mode == .light ? coachHex(0xD97706) : coachHex(0xFBBF24)
    }
}
