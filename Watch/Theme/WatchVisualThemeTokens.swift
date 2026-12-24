import SwiftUI

// MARK: - Tokens do tema ativo usados pelas páginas e pelo cartão da Pilha Inteligente

extension WatchVisualTheme {
    var primaryText: Color {
        switch self {
        case .artDeco: return WatchTheme.artDecoIvory
        case .solarpunk: return WatchTheme.solarpunkCream
        case .californiaSurf: return WatchTheme.californiaSurfCream
        case .classic, .eightBit, .pitWall: return WatchTheme.textPrimary
        }
    }

    var effortColor: Color {
        switch self {
        case .classic: return Color(hex: WatchTheme.Hex.stressMedium)
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitCoralAlert)
        case .pitWall: return WatchTheme.pitWallRed
        case .solarpunk: return WatchTheme.solarpunkTerracotta
        case .artDeco: return WatchTheme.artDecoCrimson
        case .californiaSurf: return WatchTheme.californiaSurfOrange
        }
    }

    var sleepColor: Color {
        switch self {
        case .classic: return WatchTheme.sleep
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitCyanSleep)
        case .pitWall: return WatchTheme.pitWallCyan
        case .solarpunk: return WatchTheme.solarpunkDew
        case .artDeco: return WatchTheme.artDecoGoldHighlight
        case .californiaSurf: return WatchTheme.californiaSurfTurquoise
        }
    }

    /// Cor do marcador brilhante das mini-barras e da ponta da sparkline.
    var markerColor: Color {
        switch self {
        case .classic: return WatchTheme.textPrimary
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitGoldXP)
        case .pitWall: return WatchTheme.pitWallCyan
        case .solarpunk: return WatchTheme.solarpunkDew
        case .artDeco: return WatchTheme.artDecoGoldHighlight
        case .californiaSurf: return WatchTheme.californiaSurfMustard
        }
    }

    /// Botão "+" (Check-in) no topo das páginas.
    var checkInButtonColor: Color {
        switch self {
        case .classic: return WatchTheme.checkIn
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitGoldXP)
        case .pitWall: return WatchTheme.pitWallRed
        case .solarpunk: return WatchTheme.solarpunkBrass
        case .artDeco: return WatchTheme.artDecoEmerald
        case .californiaSurf: return WatchTheme.californiaSurfOrange
        }
    }

    var inRangeColor: Color { WatchTheme.batteryColor(for: 100, visualTheme: self) }
    var warningColor: Color { WatchTheme.batteryColor(for: 50, visualTheme: self) }
    var lowColor: Color { WatchTheme.batteryColor(for: 10, visualTheme: self) }

    func numberFont(_ size: CGFloat) -> Font {
        switch self {
        case .eightBit: return WatchTheme.pixelNumberFont(size: size * 0.74, relativeTo: .title3)
        case .pitWall: return WatchTheme.pitWallMonoFont(size: size * 0.92, weight: .bold)
        case .artDeco: return .system(size: size, weight: .semibold, design: .serif)
        case .classic, .solarpunk, .californiaSurf: return .system(size: size, weight: .bold, design: .rounded)
        }
    }

    func labelFont(_ size: CGFloat) -> Font {
        switch self {
        case .pitWall: return WatchTheme.pitWallMonoFont(size: size * 0.95, weight: .semibold)
        case .artDeco: return .system(size: size, weight: .medium, design: .serif)
        case .classic, .eightBit, .solarpunk, .californiaSurf: return .system(size: size, weight: .medium, design: .rounded)
        }
    }

    /// Telemetria do F1 em caixa alta; demais temas mantêm o texto natural.
    func label(_ text: String) -> String {
        self == .pitWall ? text.uppercased() : text
    }
}

extension StressMoodLevel {
    /// Rótulo curto de zona no pulso (mesmos cortes 25/50/75 do iPhone).
    var watchLabel: String {
        switch self {
        case .great: return "Baixo"
        case .normal: return "Normal"
        case .payAttention: return "Atenção"
        case .overload: return "Alto"
        }
    }
}

/// Barra grossa da bateria: cápsula, blocos HP (8-Bit) ou faixa reta (F1).
struct WatchBatteryBar: View {
    @Environment(\.watchVisualTheme) private var theme
    let level: Int
    let tint: Color

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme == .eightBit || theme == .pitWall ? 1 : 6, style: .continuous)
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                shape.fill(Color.white.opacity(0.22))
                shape
                    .fill(LinearGradient(colors: [tint.opacity(0.72), tint], startPoint: .leading, endPoint: .trailing))
                    .frame(width: level > 0 ? max(12, geo.size.width * CGFloat(min(level, 100)) / 100) : 0)
            }
            .mask {
                HStack(spacing: theme == .eightBit ? 2 : 0) {
                    ForEach(0..<(theme == .eightBit ? 12 : 1), id: \.self) { _ in Rectangle() }
                }
            }
        }
        .accessibilityHidden(true)
    }
}
