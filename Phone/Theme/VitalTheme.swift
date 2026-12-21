import SwiftUI

/// Raios comuns aos 8 temas. As cores vivem em `ThemePalette` (`@Environment(\.vitalTheme)`)
/// e as formas de cards e controles em `ThemeSurface.swift`.
enum VitalTheme {
    enum Radii {
        static let innerCard: CGFloat = 22
        static let nestedTile: CGFloat = 14

        /// Raio de elementos menores: reto no 8-Bit, quase reto no Pit Wall e no Art Déco.
        static func adaptive(_ radius: CGFloat, for mode: AppThemeMode) -> CGFloat {
            switch mode {
            case .eightBit: return 0
            case .pitWall, .artDeco: return min(radius, 4)
            case .solarpunk: return min(radius, 18)
            case .light, .darkGray, .megaDark, .californiaSurf: return radius
            }
        }
    }
}
