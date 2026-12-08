import SwiftUI

/// Design system exclusivo do watchOS (zero UIKit).
///
/// Fundo OLED preto puro (`#000000`, HIG watchOS) com cartões grafite (`#141619` / `#1C1F24`)
/// e cores semânticas do VitalPulse. Tipografia sempre por estilos dinâmicos (Dynamic Type);
/// medidas gráficas são *bases* para `@ScaledMetric` nas views, nunca alturas rígidas de texto.
enum WatchTheme {
    enum Hex {
        static let background: UInt32 = 0x000000
        static let surface: UInt32 = 0x141619
        static let surfaceElevated: UInt32 = 0x1C1F24
        static let textPrimary: UInt32 = 0xFFFFFF
        static let textSecondary: UInt32 = 0xA3ABB6
        static let charge: UInt32 = 0x5EE38A      // esmeralda / verde-lima: carga alta
        static let drain: UInt32 = 0xFFB547       // âmbar: atenção / dreno
        static let low: UInt32 = 0xFF6B5E         // carga baixa
        static let sleep: UInt32 = 0x6FD3FF       // ciano: sono
        static let hrv: UInt32 = 0xB49BFF         // violeta: VFC
        static let heart: UInt32 = 0xFF6F91       // FC
        static let stressRest: UInt32 = 0x4FA8FF
        static let stressLow: UInt32 = 0xFFC857
        static let stressMedium: UInt32 = 0xFF9446
        static let stressHigh: UInt32 = 0xFF5A4E
        static let workout: UInt32 = 0x3DD9C1
    }

    static let background = Color(hex: Hex.background)
    static let surface = Color(hex: Hex.surface)
    static let surfaceElevated = Color(hex: Hex.surfaceElevated)
    static let textPrimary = Color(hex: Hex.textPrimary)
    static let textSecondary = Color(hex: Hex.textSecondary)
    static let charge = Color(hex: Hex.charge)
    static let drain = Color(hex: Hex.drain)
    static let low = Color(hex: Hex.low)
    static let sleep = Color(hex: Hex.sleep)
    static let hrv = Color(hex: Hex.hrv)
    static let heart = Color(hex: Hex.heart)
    static let workout = Color(hex: Hex.workout)

    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 6
        static let m: CGFloat = 8
        static let l: CGFloat = 12
    }

    enum Radius {
        static let card: CGFloat = 14
        static let pill: CGFloat = 10
    }

    /// Bases para `@ScaledMetric` (escalam com Dynamic Type).
    enum Metric {
        static let cardPadding: CGFloat = 8
        static let ringDiameter: CGFloat = 92
        static let ringLineWidth: CGFloat = 9
        static let chartHeight: CGFloat = 64
        static let statusDot: CGFloat = 6
        /// Área de toque mínima confortável no pulso (HIG: >= 44 pt).
        static let minTapTarget: CGFloat = 44
        /// Teto do anel para caber em 42mm mesmo com Dynamic Type grande.
        static let ringMaxDiameter: CGFloat = 132
    }

    static func batteryColor(for level: Int) -> Color {
        switch level {
        case 60...: return charge
        case 30..<60: return drain
        default: return low
        }
    }

    enum StressBand: String, CaseIterable, Sendable {
        case rest
        case low
        case medium
        case high

        init(value: Int) {
            switch value {
            case ..<26: self = .rest
            case 26..<51: self = .low
            case 51..<76: self = .medium
            default: self = .high
            }
        }

        var label: String {
            switch self {
            case .rest: return "Repouso"
            case .low: return "Baixo"
            case .medium: return "Médio"
            case .high: return "Alto"
            }
        }

        var hex: UInt32 {
            switch self {
            case .rest: return Hex.stressRest
            case .low: return Hex.stressLow
            case .medium: return Hex.stressMedium
            case .high: return Hex.stressHigh
            }
        }

        var color: Color { Color(hex: hex) }
    }

    static func stressColor(for value: Int?) -> Color {
        guard let value else { return textSecondary }
        return StressBand(value: value).color
    }
}

extension Color {
    /// Cor sRGB a partir de `0xRRGGBB` (sem UIKit).
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
