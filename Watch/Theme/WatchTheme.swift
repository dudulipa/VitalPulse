import SwiftUI

/// Design system exclusivo do watchOS (zero UIKit), inspirado em Apple Sinais Vitais e Bevel.
///
/// Fundo OLED preto puro (`#000000`) com brilho ambiente semântico por página via
/// `.containerBackground(for: .navigation)`, superfícies translúcidas com borda fina de 0.75pt
/// e tipografia `SF Rounded` escalável por Dynamic Type / `@ScaledMetric` (otimizada para 42mm).
enum WatchTheme {
    enum Hex {
        static let background: UInt32 = 0x000000
        static let surface: UInt32 = 0x141619
        static let surfaceElevated: UInt32 = 0x1C1F24
        static let textPrimary: UInt32 = 0xFFFFFF
        static let textSecondary: UInt32 = 0xA3ABB6

        // Bateria Corporal (dinâmica por faixa)
        static let charge: UInt32 = 0x2EE58B        // >= 70: verde-menta / esmeralda
        static let drain: UInt32 = 0xFFB340         // 40–69: âmbar dourado
        static let low: UInt32 = 0xFF6B4A           // < 40: coral / laranja quente

        // Vitals & Radar
        static let vitalsIndigo: UInt32 = 0x5E5CE6  // índigo profundo
        static let sleep: UInt32 = 0x38BDF8         // ciano profundo
        static let hrv: UInt32 = 0xA78BFA           // lavanda / VFC
        static let heart: UInt32 = 0xFF6B6B         // coral cardíaco

        // Stress 24h
        static let stressRest: UInt32 = 0x38BDF8    // azul-calmo
        static let stressLow: UInt32 = 0xFFD166     // amarelo suave
        static let stressMedium: UInt32 = 0xFF9F0A  // laranja-âmbar
        static let stressHigh: UInt32 = 0xFF5A4E    // coral alto
        static let workout: UInt32 = 0x2DD4BF       // verde-água treino/EPOC

        // Check-in Rápido
        static let checkIn: UInt32 = 0x8B5CF6       // roxo-violeta suave

        // Tema 8-Bit (Dark RPG — Watch 42mm)
        static let eightBitBackground: UInt32 = 0x0C0F1A
        static let eightBitSurface: UInt32 = 0x171C2E
        static let eightBitSurfaceElevated: UInt32 = 0x252D44
        static let eightBitBorder: UInt32 = 0x3E4E78
        static let eightBitOutline: UInt32 = 0x080A10
        static let eightBitGreenHP: UInt32 = 0x38E57C
        static let eightBitGoldXP: UInt32 = 0xFFCC33
        static let eightBitCyanSleep: UInt32 = 0x48B8FF
        static let eightBitCoralAlert: UInt32 = 0xFF4D5E

        // Tema Pit Wall F1 (Modo Cockpit OLED — Watch 42mm)
        static let pitWallBackground: UInt32 = 0x07090C
        static let pitWallSurface: UInt32 = 0x121720
        static let pitWallSurfaceElevated: UInt32 = 0x19202D
        static let pitWallBorder: UInt32 = 0x2B394F
        static let pitWallCyan: UInt32 = 0x00E5FF
        static let pitWallGreen: UInt32 = 0x22E584
        static let pitWallAmber: UInt32 = 0xFFD12E
        static let pitWallRed: UInt32 = 0xFF4D2E

        // Tema Solarpunk (Modo Bio-Lab 42mm)
        static let solarpunkBackground: UInt32 = 0x07110D
        static let solarpunkSurface: UInt32 = 0x102019
        static let solarpunkSurfaceElevated: UInt32 = 0x172D23
        static let solarpunkBrass: UInt32 = 0xC88A3E
        static let solarpunkChlorophyll: UInt32 = 0x34D399
        static let solarpunkPollen: UInt32 = 0xFBBF24
        static let solarpunkDew: UInt32 = 0x38BDF8
        static let solarpunkTerracotta: UInt32 = 0xE86A4A
        static let solarpunkCream: UInt32 = 0xF3F7F2

        // Tema Art Déco 1920 (Modo Dress Watch 1920 — 42mm)
        static let artDecoBackground: UInt32 = 0x060608
        static let artDecoSurface: UInt32 = 0x111218
        static let artDecoSurfaceElevated: UInt32 = 0x191B24
        static let artDecoGold: UInt32 = 0xD4AF37
        static let artDecoGoldHighlight: UInt32 = 0xF3DE8A
        static let artDecoEmerald: UInt32 = 0x2DD4BF
        static let artDecoAmber: UInt32 = 0xF59E0B
        static let artDecoCrimson: UInt32 = 0xD64550
        static let artDecoIvory: UInt32 = 0xF5EFE0

        // Tema Califórnia Surf 70 (Modo Sunset Surf — 42mm)
        static let californiaSurfBackground: UInt32 = 0x0E0B16
        static let californiaSurfSurface: UInt32 = 0x1C1628
        static let californiaSurfSurfaceElevated: UInt32 = 0x2B233D
        static let californiaSurfOrange: UInt32 = 0xFF6B35
        static let californiaSurfMustard: UInt32 = 0xF7B538
        static let californiaSurfTurquoise: UInt32 = 0x2EC4B6
        static let californiaSurfPalm: UInt32 = 0x34D399
        static let californiaSurfCoral: UInt32 = 0xFF5A36
        static let californiaSurfCream: UInt32 = 0xFAF3E6
    }

    // Cores do tema 8-Bit no Watch
    static let eightBitBackground = Color(hex: Hex.eightBitBackground)
    static let eightBitSurface = Color(hex: Hex.eightBitSurface)
    static let eightBitSurfaceElevated = Color(hex: Hex.eightBitSurfaceElevated)
    static let eightBitBorder = Color(hex: Hex.eightBitBorder)
    static let eightBitOutline = Color(hex: Hex.eightBitOutline)

    // Cores do tema Pit Wall F1 (Modo Cockpit OLED) no Watch
    static let pitWallBackground = Color(hex: Hex.pitWallBackground)
    static let pitWallSurface = Color(hex: Hex.pitWallSurface)
    static let pitWallSurfaceElevated = Color(hex: Hex.pitWallSurfaceElevated)
    static let pitWallBorder = Color(hex: Hex.pitWallBorder)
    static let pitWallCyan = Color(hex: Hex.pitWallCyan)
    static let pitWallGreen = Color(hex: Hex.pitWallGreen)
    static let pitWallAmber = Color(hex: Hex.pitWallAmber)
    static let pitWallRed = Color(hex: Hex.pitWallRed)

    // Cores do tema Solarpunk (Modo Bio-Lab 42mm) no Watch
    static let solarpunkBackground = Color(hex: Hex.solarpunkBackground)
    static let solarpunkSurface = Color(hex: Hex.solarpunkSurface)
    static let solarpunkSurfaceElevated = Color(hex: Hex.solarpunkSurfaceElevated)
    static let solarpunkBrass = Color(hex: Hex.solarpunkBrass)
    static let solarpunkChlorophyll = Color(hex: Hex.solarpunkChlorophyll)
    static let solarpunkPollen = Color(hex: Hex.solarpunkPollen)
    static let solarpunkDew = Color(hex: Hex.solarpunkDew)
    static let solarpunkTerracotta = Color(hex: Hex.solarpunkTerracotta)
    static let solarpunkCream = Color(hex: Hex.solarpunkCream)

    // Cores do tema Art Déco 1920 (Modo Dress Watch 1920 — 42mm) no Watch
    static let artDecoBackground = Color(hex: Hex.artDecoBackground)
    static let artDecoSurface = Color(hex: Hex.artDecoSurface)
    static let artDecoSurfaceElevated = Color(hex: Hex.artDecoSurfaceElevated)
    static let artDecoGold = Color(hex: Hex.artDecoGold)
    static let artDecoGoldHighlight = Color(hex: Hex.artDecoGoldHighlight)
    static let artDecoEmerald = Color(hex: Hex.artDecoEmerald)
    static let artDecoAmber = Color(hex: Hex.artDecoAmber)
    static let artDecoCrimson = Color(hex: Hex.artDecoCrimson)
    static let artDecoIvory = Color(hex: Hex.artDecoIvory)

    // Cores do tema Califórnia Surf 70 (Modo Pôr do Sol Califórnia — 42mm) no Watch
    static let californiaSurfBackground = Color(hex: Hex.californiaSurfBackground)
    static let californiaSurfSurface = Color(hex: Hex.californiaSurfSurface)
    static let californiaSurfSurfaceElevated = Color(hex: Hex.californiaSurfSurfaceElevated)
    static let californiaSurfOrange = Color(hex: Hex.californiaSurfOrange)
    static let californiaSurfMustard = Color(hex: Hex.californiaSurfMustard)
    static let californiaSurfTurquoise = Color(hex: Hex.californiaSurfTurquoise)
    static let californiaSurfPalm = Color(hex: Hex.californiaSurfPalm)
    static let californiaSurfCoral = Color(hex: Hex.californiaSurfCoral)
    static let californiaSurfCream = Color(hex: Hex.californiaSurfCream)

    /// Fonte pixelada `Silkscreen-Regular` para números principais no modo 8-Bit do Watch (sem UIKit).
    static func pixelNumberFont(size: CGFloat, relativeTo textStyle: Font.TextStyle = .title2) -> Font {
        .custom("Silkscreen-Regular", size: size, relativeTo: textStyle)
    }

    /// Fonte monoespaçada de telemetria para o modo Cockpit OLED Pit Wall F1 no Watch 42mm.
    static func pitWallMonoFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func batteryColor(for level: Int, visualTheme: WatchVisualTheme) -> Color {
        switch visualTheme {
        case .classic:
            return batteryColor(for: level)
        case .eightBit:
            switch level {
            case 70...: return Color(hex: Hex.eightBitGreenHP)
            case 40..<70: return Color(hex: Hex.eightBitGoldXP)
            default: return Color(hex: Hex.eightBitCoralAlert)
            }
        case .pitWall:
            switch level {
            case 70...: return pitWallGreen
            case 40..<70: return pitWallAmber
            default: return pitWallRed
            }
        case .solarpunk:
            switch level {
            case 70...: return solarpunkChlorophyll
            case 40..<70: return solarpunkPollen
            default: return solarpunkTerracotta
            }
        case .artDeco:
            switch level {
            case 70...: return artDecoEmerald
            case 40..<70: return artDecoAmber
            default: return artDecoCrimson
            }
        case .californiaSurf:
            switch level {
            case 70...: return californiaSurfPalm
            case 40..<70: return californiaSurfMustard
            default: return californiaSurfCoral
            }
        }
    }

    static func batteryColor(for level: Int, isEightBit: Bool) -> Color {
        batteryColor(for: level, visualTheme: isEightBit ? .eightBit : .classic)
    }

    // Cores base e hierarquia tipográfica
    static let background = Color(hex: Hex.background)
    static let surface = Color(hex: Hex.surface)
    static let surfaceElevated = Color(hex: Hex.surfaceElevated)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.65)
    static let textTertiary = Color.white.opacity(0.42)

    // Cores semânticas vibrantes
    static let charge = Color(hex: Hex.charge)
    static let drain = Color(hex: Hex.drain)
    static let low = Color(hex: Hex.low)
    static let vitalsIndigo = Color(hex: Hex.vitalsIndigo)
    static let sleep = Color(hex: Hex.sleep)
    static let hrv = Color(hex: Hex.hrv)
    static let heart = Color(hex: Hex.heart)
    static let workout = Color(hex: Hex.workout)
    static let checkIn = Color(hex: Hex.checkIn)

    // Superfícies translúcidas (Glass Cards)
    static let glassFill = Color.white.opacity(0.07)
    static let glassHighlight = Color.white.opacity(0.11)
    static let glassStroke = Color.white.opacity(0.12)
    static let glassStrokeTop = Color.white.opacity(0.20)
    static let glassStrokeWidth: CGFloat = 0.75
    static let trackFill = Color.white.opacity(0.12)

    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 6
        static let m: CGFloat = 8
        static let l: CGFloat = 12
        /// Margem inferior generosa em todo ScrollView para evitar recorte nas curvas do 42mm.
        static let scrollBottom: CGFloat = 20
    }

    enum Radius {
        static let card: CGFloat = 16
        static let heroCard: CGFloat = 18
        static let pill: CGFloat = 12
    }

    /// Bases para `@ScaledMetric` (escalam com Dynamic Type, sem alturas fixas rígidas em cards de texto).
    enum Metric {
        static let cardPadding: CGFloat = 9
        static let compactCardPadding: CGFloat = 7
        static let ringDiameter: CGFloat = 108
        static let ringLineWidth: CGFloat = 12.5
        static let chartHeight: CGFloat = 70
        static let statusDot: CGFloat = 6
        /// Área de toque mínima confortável no pulso (HIG: >= 44 pt).
        static let minTapTarget: CGFloat = 44
        /// Teto do arco para caber acima da dobra no 42mm mesmo com Dynamic Type grande.
        static let ringMaxDiameter: CGFloat = 132
    }

    // MARK: - Bateria Corporal

    static func batteryColor(for level: Int) -> Color {
        switch level {
        case 70...: return charge
        case 40..<70: return drain
        default: return low
        }
    }

    static func batteryStatusLabel(for level: Int) -> String {
        switch level {
        case 70...: return "Pronto"
        case 40..<70: return "Estável"
        default: return "Recarregar"
        }
    }

    /// Gradiente angular suave para o arco de 270° da Bateria Corporal.
    static func batteryArcGradient(for level: Int) -> AngularGradient {
        let stops: [Gradient.Stop]
        switch level {
        case 70...:
            stops = [
                .init(color: Color(hex: 0x10B981), location: 0.0),
                .init(color: charge, location: 0.55),
                .init(color: Color(hex: 0x6EF5B0), location: 1.0)
            ]
        case 40..<70:
            stops = [
                .init(color: Color(hex: 0xF59E0B), location: 0.0),
                .init(color: drain, location: 0.55),
                .init(color: Color(hex: 0xFFD166), location: 1.0)
            ]
        default:
            stops = [
                .init(color: Color(hex: 0xEF4444), location: 0.0),
                .init(color: low, location: 0.55),
                .init(color: Color(hex: 0xFF9470), location: 1.0)
            ]
        }
        return AngularGradient(
            stops: stops,
            center: .center,
            startAngle: .degrees(0),
            endAngle: .degrees(270)
        )
    }

    // MARK: - Stress 24h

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

        /// Mesma escala do iPhone e do snapshot: 0–25 Baixo, 26–50 Normal, 51–75 Atenção, 76–100 Alto.
        var label: String {
            switch self {
            case .rest: return "Baixo"
            case .low: return "Normal"
            case .medium: return "Atenção"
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

    /// Cor do brilho ambiente da página de Stress: azul-calmo em repouso/baixo, laranja-âmbar em moderado/alto.
    static func stressAmbientColor(for currentStress: Int?) -> Color {
        guard let currentStress else { return Color(hex: Hex.stressRest) }
        return currentStress >= 51 ? Color(hex: Hex.stressMedium) : Color(hex: Hex.stressRest)
    }

    // MARK: - VFC & Hooper

    static func hrvStatusColor(for status: String, hasValue: Bool) -> Color {
        guard hasValue else { return textTertiary }
        let normalized = status.lowercased()
        if normalized.contains("abaixo") || normalized.contains("fora") {
            return low
        }
        if normalized.contains("calibr") {
            return drain
        }
        return charge
    }

    /// Escala cromática do Índice de Hooper (1 verde-menta → 7 coral).
    static func hooperColor(for value: Int?) -> Color {
        guard let value else { return textTertiary }
        switch value {
        case 1...2: return charge
        case 3...4: return Color(hex: Hex.stressLow)
        case 5: return drain
        default: return low
        }
    }

    // MARK: - Tons de Status & Tendências (UI v2)

    static func statusColor(for toneRaw: String) -> Color {
        switch toneRaw.lowercased() {
        case WatchMetricHistory.toneOptimal: return sleep
        case WatchMetricHistory.toneNormal: return charge
        case WatchMetricHistory.toneWarning: return drain
        default: return textTertiary
        }
    }

    static func metricAccentColor(for metricID: String, statusToneRaw: String) -> Color {
        if statusToneRaw.lowercased() == WatchMetricHistory.toneWarning {
            return drain
        }
        switch metricID {
        case WatchMetricHistory.sleepID: return sleep
        case WatchMetricHistory.hrvID: return hrv
        case WatchMetricHistory.restingHRID: return heart
        case WatchMetricHistory.respiratoryRateID: return workout
        case WatchMetricHistory.wristTempID: return drain
        case WatchMetricHistory.batteryID: return charge
        case WatchMetricHistory.stressID: return Color(hex: Hex.stressMedium)
        default: return statusColor(for: statusToneRaw)
        }
    }

    static func trendColor(for trend: WatchMetricTrendDelta) -> Color {
        if trend.directionRaw == WatchMetricTrendDelta.directionFlat {
            return textSecondary
        }
        switch trend.isPositive {
        case true: return charge
        case false: return low
        case nil: return sleep
        }
    }

    static func trendSymbol(for trend: WatchMetricTrendDelta) -> String {
        switch trend.directionRaw {
        case WatchMetricTrendDelta.directionUp: return "arrow.up"
        case WatchMetricTrendDelta.directionDown: return "arrow.down"
        default: return "arrow.right"
        }
    }

    static func metricSymbol(for metricID: String) -> String {
        switch metricID {
        case WatchMetricHistory.sleepID: return "moon.zzz.fill"
        case WatchMetricHistory.hrvID: return "waveform.path.ecg"
        case WatchMetricHistory.restingHRID: return "heart.fill"
        case WatchMetricHistory.respiratoryRateID: return "lungs.fill"
        case WatchMetricHistory.wristTempID: return "thermometer.medium"
        case WatchMetricHistory.batteryID: return "bolt.fill"
        case WatchMetricHistory.stressID: return "gauge.with.needle.fill"
        default: return "chart.xyaxis.line"
        }
    }
}

enum WatchVisualTheme: String, Sendable {
    case classic
    case eightBit
    case pitWall
    case solarpunk
    case artDeco
    case californiaSurf
}

private struct WatchEightBitThemeEnvironmentKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private struct WatchVisualThemeEnvironmentKey: EnvironmentKey {
    static let defaultValue: WatchVisualTheme = .classic
}

extension EnvironmentValues {
    var watchEightBitTheme: Bool {
        get { self[WatchEightBitThemeEnvironmentKey.self] }
        set { self[WatchEightBitThemeEnvironmentKey.self] = newValue }
    }

    var watchVisualTheme: WatchVisualTheme {
        get { self[WatchVisualThemeEnvironmentKey.self] }
        set { self[WatchVisualThemeEnvironmentKey.self] = newValue }
    }
}

/// Retângulo chanfrado a 45° para o Modo Cockpit OLED Pit Wall F1 no Apple Watch (zero UIKit).
struct WatchChamferedRectangle: InsettableShape, Sendable {
    var cut: CGFloat = 6
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> WatchChamferedRectangle {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard r.width > 0, r.height > 0 else { return Path() }
        let c = min(cut, min(r.width, r.height) * 0.40)

        var path = Path()
        path.move(to: CGPoint(x: r.minX + c, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY + c))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        path.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY - c))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        path.closeSubpath()
        return path
    }
}

/// Fundo OLED com brilho ambiente sutil saindo do topo na cor semântica da tela
/// (`topOpacity` no topo → `#000000` puro na base), aplicado via `.containerBackground(for: .navigation)`.
/// No tema 8-Bit usa fundo sólido `#0C0F1A`; no Pit Wall F1 usa Modo Cockpit OLED `#07090C` com leve halo ciano no topo.
struct WatchAmbientBackground: View {
    @Environment(\.watchEightBitTheme) private var isEightBit
    @Environment(\.watchVisualTheme) private var visualTheme

    let accent: Color
    var secondary: Color? = nil
    var topOpacity: Double = 0.24

    var body: some View {
        if isEightBit || visualTheme == .eightBit {
            WatchTheme.eightBitBackground
                .ignoresSafeArea()
        } else if visualTheme == .pitWall {
            ZStack {
                WatchTheme.pitWallBackground
                LinearGradient(
                    stops: [
                        .init(color: WatchTheme.pitWallCyan.opacity(0.14), location: 0.0),
                        .init(color: WatchTheme.pitWallBackground, location: 0.55)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea()
        } else if visualTheme == .solarpunk {
            ZStack {
                WatchTheme.solarpunkBackground
                LinearGradient(
                    stops: [
                        .init(color: WatchTheme.solarpunkChlorophyll.opacity(0.16), location: 0.0),
                        .init(color: WatchTheme.solarpunkBrass.opacity(0.06), location: 0.35),
                        .init(color: WatchTheme.solarpunkBackground, location: 0.72)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea()
        } else if visualTheme == .artDeco {
            ZStack {
                WatchTheme.artDecoBackground
                LinearGradient(
                    stops: [
                        .init(color: WatchTheme.artDecoGold.opacity(0.14), location: 0.0),
                        .init(color: WatchTheme.artDecoEmerald.opacity(0.05), location: 0.36),
                        .init(color: WatchTheme.artDecoBackground, location: 0.72)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea()
        } else if visualTheme == .californiaSurf {
            ZStack {
                WatchTheme.californiaSurfBackground
                LinearGradient(
                    stops: [
                        .init(color: WatchTheme.californiaSurfOrange.opacity(0.22), location: 0.0),
                        .init(color: WatchTheme.californiaSurfMustard.opacity(0.07), location: 0.34),
                        .init(color: WatchTheme.californiaSurfBackground, location: 0.72)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea()
        } else {
            ZStack {
                WatchTheme.background
                LinearGradient(
                    stops: [
                        .init(color: accent.opacity(topOpacity), location: 0.0),
                        .init(color: (secondary ?? accent).opacity(topOpacity * 0.40), location: 0.42),
                        .init(color: WatchTheme.background, location: 0.86)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                RadialGradient(
                    stops: [
                        .init(color: accent.opacity(topOpacity * 0.82), location: 0.0),
                        .init(color: .clear, location: 0.72)
                    ],
                    center: UnitPoint(x: 0.5, y: 0.04),
                    startRadius: 4,
                    endRadius: 150
                )
            }
            .ignoresSafeArea()
        }
    }
}

/// Modificador de cartão translúcido (Glass Card) com borda especular fina de 0.75pt e cantos contínuos de 16pt.
/// No tema 8-Bit aplica raio `0` e borda sólida `2pt` (`#3E4E78`).
struct WatchGlassSurface: ViewModifier {
    @Environment(\.watchEightBitTheme) private var isEightBit
    @Environment(\.watchVisualTheme) private var visualTheme

    var tint: Color? = nil
    var cornerRadius: CGFloat = WatchTheme.Radius.card
    var isSelected: Bool = false
    /// Faixa tripla 70s do Surf: só nos cards principais grandes (pílulas e botões ficam limpos).
    var retroStripe: Bool = false

    func body(content: Content) -> some View {
        if isEightBit || visualTheme == .eightBit {
            content
                .background {
                    ZStack {
                        Rectangle().fill(WatchTheme.eightBitSurface)
                        if let tint {
                            Rectangle().fill(tint.opacity(isSelected ? 0.20 : 0.08))
                        }
                    }
                }
                .overlay {
                    Rectangle()
                        .strokeBorder(
                            isSelected ? (tint ?? WatchTheme.eightBitBorder) : WatchTheme.eightBitBorder,
                            lineWidth: 2
                        )
                }
        } else if visualTheme == .pitWall {
            let shape = WatchChamferedRectangle(cut: 6)
            let border = isSelected ? (tint ?? WatchTheme.pitWallCyan) : WatchTheme.pitWallCyan.opacity(0.35)
            content
                .background {
                    ZStack {
                        shape.fill(WatchTheme.pitWallSurface)
                        if let tint {
                            shape.fill(tint.opacity(isSelected ? 0.18 : 0.07))
                        }
                    }
                }
                .overlay {
                    shape.strokeBorder(border, lineWidth: isSelected ? 1.25 : 0.9)
                }
        } else if visualTheme == .solarpunk {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            let border = isSelected ? (tint ?? WatchTheme.solarpunkChlorophyll) : WatchTheme.solarpunkBrass.opacity(0.62)
            content
                .background {
                    ZStack {
                        shape.fill(WatchTheme.solarpunkSurface)
                        if let tint {
                            shape.fill(tint.opacity(isSelected ? 0.18 : 0.07))
                        }
                    }
                }
                .overlay {
                    shape.strokeBorder(border, lineWidth: 1.2)
                }
        } else if visualTheme == .artDeco {
            let outer = WatchArtDecoSteppedRectangle(step: 4.5)
            let inner = WatchArtDecoSteppedRectangle(step: 3.0, insetAmount: 2.2)
            let border = isSelected ? (tint ?? WatchTheme.artDecoGold) : WatchTheme.artDecoGold.opacity(0.72)
            content
                .background {
                    ZStack {
                        outer.fill(WatchTheme.artDecoSurface)
                        if let tint {
                            outer.fill(tint.opacity(isSelected ? 0.16 : 0.06))
                        }
                    }
                }
                .overlay {
                    outer.strokeBorder(border, lineWidth: 1.0)
                }
                .overlay {
                    inner.strokeBorder(WatchTheme.artDecoGold.opacity(0.28), lineWidth: 0.6)
                }
        } else if visualTheme == .californiaSurf {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            let border = isSelected ? (tint ?? WatchTheme.californiaSurfOrange) : WatchTheme.californiaSurfOrange.opacity(0.60)
            content
                .background {
                    ZStack {
                        shape.fill(WatchTheme.californiaSurfSurface)
                        if let tint {
                            shape.fill(tint.opacity(isSelected ? 0.18 : 0.07))
                        }
                    }
                }
                .overlay {
                    ZStack {
                        shape.strokeBorder(border, lineWidth: 1.2)
                        shape.inset(by: 2.4).strokeBorder(WatchTheme.californiaSurfTurquoise.opacity(0.30), lineWidth: 0.7)
                        // Faixa tripla 70s (laranja, mostarda, turquesa) sobre a borda superior, como no iPhone.
                        if retroStripe {
                        VStack(spacing: 1) {
                            Capsule().fill(WatchTheme.californiaSurfOrange).frame(height: 1.6)
                            Capsule().fill(WatchTheme.californiaSurfMustard).frame(height: 1.6)
                            Capsule().fill(WatchTheme.californiaSurfTurquoise).frame(height: 1.6)
                        }
                        .frame(width: 22)
                        .padding(.leading, max(cornerRadius, 10) + 2)
                        .offset(y: -2.4)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        }
                    }
                    .allowsHitTesting(false)
                }
        } else {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            content
                .background {
                    ZStack {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    WatchTheme.glassHighlight,
                                    WatchTheme.glassFill
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        if let tint {
                            shape.fill(tint.opacity(isSelected ? 0.24 : 0.10))
                        }
                    }
                }
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                isSelected ? (tint ?? WatchTheme.glassStrokeTop).opacity(0.85) : WatchTheme.glassStrokeTop,
                                isSelected ? (tint ?? WatchTheme.glassStroke).opacity(0.35) : WatchTheme.glassStroke
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isSelected ? 1.15 : WatchTheme.glassStrokeWidth
                    )
                }
        }
    }
}

// MARK: - Medidores em Blocos HP para o Apple Watch 42mm (Tema 8-Bit)

/// Arco aberto de `270°` da Bateria Corporal segmentado em 16 blocos HP discretos (otimizado para 42mm).
struct WatchPixelHPBatteryArcView: View {
    let progress: Double
    let activeColor: Color
    var thickness: CGFloat = 12
    var segmentCount: Int = 16

    private var filledCount: Int {
        let clamped = min(max(progress, 0.0), 1.0)
        guard clamped > 0 else { return 0 }
        return max(1, min(segmentCount, Int((clamped * Double(segmentCount)).rounded())))
    }

    var body: some View {
        let lit = filledCount
        Canvas(rendersAsynchronously: false) { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outerR = side / 2 - 1
            let innerR = max(4, outerR - thickness)
            let startBase = 135.0
            let sweep = 270.0
            let stepDeg = sweep / Double(segmentCount)
            let gapDeg = 3.6
            let spanDeg = max(2.0, stepDeg - gapDeg)

            for idx in 0..<segmentCount {
                let a1 = (startBase + Double(idx) * stepDeg + gapDeg / 2.0) * .pi / 180.0
                let a2 = a1 + spanDeg * .pi / 180.0
                var path = Path()
                path.move(to: CGPoint(x: center.x + cos(a1) * innerR, y: center.y + sin(a1) * innerR))
                path.addLine(to: CGPoint(x: center.x + cos(a1) * outerR, y: center.y + sin(a1) * outerR))
                path.addLine(to: CGPoint(x: center.x + cos(a2) * outerR, y: center.y + sin(a2) * outerR))
                path.addLine(to: CGPoint(x: center.x + cos(a2) * innerR, y: center.y + sin(a2) * innerR))
                path.closeSubpath()

                context.fill(path, with: .color(idx < lit ? activeColor : WatchTheme.eightBitSurfaceElevated))
                context.stroke(
                    path,
                    with: .color(WatchTheme.eightBitOutline),
                    style: StrokeStyle(lineWidth: 1.0, lineJoin: .miter)
                )
            }
        }
        .accessibilityHidden(true)
    }
}

/// Anel fechado de `360°` segmentado em 12 blocos HP discretos para os mini-anéis do Watch 42mm.
struct WatchPixelHPRingView: View {
    let progress: Double
    let activeColor: Color
    var thickness: CGFloat = 6
    var segmentCount: Int = 12

    private var filledCount: Int {
        let clamped = min(max(progress, 0.0), 1.0)
        guard clamped > 0 else { return 0 }
        return max(1, min(segmentCount, Int((clamped * Double(segmentCount)).rounded())))
    }

    var body: some View {
        let lit = filledCount
        Canvas(rendersAsynchronously: false) { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outerR = side / 2 - 0.8
            let innerR = max(2, outerR - thickness)
            let stepDeg = 360.0 / Double(segmentCount)
            let gapDeg = 6.5
            let spanDeg = max(2.0, stepDeg - gapDeg)

            for idx in 0..<segmentCount {
                let a1 = (-90.0 + Double(idx) * stepDeg + gapDeg / 2.0) * .pi / 180.0
                let a2 = a1 + spanDeg * .pi / 180.0
                var path = Path()
                path.move(to: CGPoint(x: center.x + cos(a1) * innerR, y: center.y + sin(a1) * innerR))
                path.addLine(to: CGPoint(x: center.x + cos(a1) * outerR, y: center.y + sin(a1) * outerR))
                path.addLine(to: CGPoint(x: center.x + cos(a2) * outerR, y: center.y + sin(a2) * outerR))
                path.addLine(to: CGPoint(x: center.x + cos(a2) * innerR, y: center.y + sin(a2) * innerR))
                path.closeSubpath()

                context.fill(path, with: .color(idx < lit ? activeColor : WatchTheme.eightBitSurfaceElevated))
                context.stroke(
                    path,
                    with: .color(WatchTheme.eightBitOutline),
                    style: StrokeStyle(lineWidth: 0.8, lineJoin: .miter)
                )
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Tacômetro Compacto Cockpit OLED para Apple Watch 42mm (Tema Pit Wall F1)

/// Tacômetro radial de 270° para Bateria Corporal no Modo Cockpit OLED do Watch 42mm.
struct WatchPitWallTachometerArcView: View {
    let progress: Double
    let activeColor: Color
    var thickness: CGFloat = 9.5

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        Canvas(rendersAsynchronously: false) { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outerR = side / 2 - 1.5
            let trackR = outerR - thickness * 0.72
            let startDeg = 135.0
            let sweepDeg = 270.0

            // Trilho grafite
            var track = Path()
            track.addArc(
                center: center,
                radius: trackR,
                startAngle: .degrees(startDeg),
                endAngle: .degrees(startDeg + sweepDeg),
                clockwise: false
            )
            context.stroke(
                track,
                with: .color(WatchTheme.pitWallSurfaceElevated),
                style: StrokeStyle(lineWidth: thickness * 0.72, lineCap: .butt)
            )

            // Arco luminoso de carga ERS
            if clamped > 0 {
                var active = Path()
                active.addArc(
                    center: center,
                    radius: trackR,
                    startAngle: .degrees(startDeg),
                    endAngle: .degrees(startDeg + sweepDeg * clamped),
                    clockwise: false
                )
                context.stroke(
                    active,
                    with: .color(activeColor.opacity(0.28)),
                    style: StrokeStyle(lineWidth: thickness * 1.05, lineCap: .butt)
                )
                context.stroke(
                    active,
                    with: .color(activeColor),
                    style: StrokeStyle(lineWidth: thickness * 0.72, lineCap: .butt)
                )
            }

            // 20 ticks radiais (principais a cada 10%)
            let ticks = 20
            for idx in 0...ticks {
                let frac = Double(idx) / Double(ticks)
                let rad = (startDeg + frac * sweepDeg) * .pi / 180.0
                let isMajor = (idx % 2 == 0)
                let inR = outerR - (isMajor ? 4.8 : 2.6)
                var tick = Path()
                tick.move(to: CGPoint(x: center.x + cos(rad) * inR, y: center.y + sin(rad) * inR))
                tick.addLine(to: CGPoint(x: center.x + cos(rad) * outerR, y: center.y + sin(rad) * outerR))

                let isLit = frac <= clamped + 0.001 && clamped > 0
                let color: Color = isLit
                    ? (frac >= 0.85 ? WatchTheme.pitWallRed : WatchTheme.pitWallCyan)
                    : WatchTheme.pitWallBorder
                context.stroke(tick, with: .color(color), lineWidth: isMajor ? 1.4 : 0.8)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Mini-tacômetro fechado 360° para o trio superior no Modo Cockpit OLED do Watch 42mm.
struct WatchPitWallMiniTachRingView: View {
    let progress: Double
    let activeColor: Color
    var thickness: CGFloat = 5.0

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        Canvas(rendersAsynchronously: false) { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = side / 2 - thickness * 0.7

            var track = Path()
            track.addArc(center: center, radius: r, startAngle: .degrees(-90), endAngle: .degrees(270), clockwise: false)
            context.stroke(track, with: .color(WatchTheme.pitWallSurfaceElevated), style: StrokeStyle(lineWidth: thickness, lineCap: .butt))

            if clamped > 0 {
                var active = Path()
                active.addArc(center: center, radius: r, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * clamped), clockwise: false)
                context.stroke(active, with: .color(activeColor), style: StrokeStyle(lineWidth: thickness, lineCap: .butt))
            }

            let ticks = 12
            let outerR = side / 2 - 0.5
            for idx in 0..<ticks {
                let rad = (-90.0 + Double(idx) * 30.0) * .pi / 180.0
                var tick = Path()
                tick.move(to: CGPoint(x: center.x + cos(rad) * (outerR - 2.5), y: center.y + sin(rad) * (outerR - 2.5)))
                tick.addLine(to: CGPoint(x: center.x + cos(rad) * outerR, y: center.y + sin(rad) * outerR))
                context.stroke(tick, with: .color(WatchTheme.pitWallCyan.opacity(0.45)), lineWidth: 0.9)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Arco Botânico Bio-Lab 42mm para Apple Watch (Tema Solarpunk)

/// Arco aberto de 270° da Bateria Corporal no Modo Bio-Lab 42mm:
/// trilho fino de latão concêntrico interno + arco orgânico clorofila + gotícula luminosa na ponta.
struct WatchSolarpunkBotanicalArcView: View {
    let progress: Double
    let activeColor: Color
    var thickness: CGFloat = 10.5

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        Canvas(rendersAsynchronously: false) { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let trackR = side / 2 - thickness * 0.78
            let innerBrassR = max(6, trackR - thickness * 0.82)
            let startDeg = 135.0
            let sweepDeg = 270.0

            // Trilho interno concêntrico fino em latão escovado
            var brassInner = Path()
            brassInner.addArc(
                center: center,
                radius: innerBrassR,
                startAngle: .degrees(startDeg),
                endAngle: .degrees(startDeg + sweepDeg),
                clockwise: false
            )
            context.stroke(
                brassInner,
                with: .color(WatchTheme.solarpunkBrass.opacity(0.55)),
                style: StrokeStyle(lineWidth: 1.2, lineCap: .round)
            )

            // Trilho translúcido escuro do arco principal
            var track = Path()
            track.addArc(
                center: center,
                radius: trackR,
                startAngle: .degrees(startDeg),
                endAngle: .degrees(startDeg + sweepDeg),
                clockwise: false
            )
            context.stroke(
                track,
                with: .color(WatchTheme.solarpunkSurfaceElevated),
                style: StrokeStyle(lineWidth: thickness * 0.78, lineCap: .round)
            )

            // Arco botânico clorofila luminoso + gotícula na ponta
            if clamped > 0 {
                let endDeg = startDeg + sweepDeg * clamped
                var active = Path()
                active.addArc(
                    center: center,
                    radius: trackR,
                    startAngle: .degrees(startDeg),
                    endAngle: .degrees(endDeg),
                    clockwise: false
                )
                context.stroke(
                    active,
                    with: .color(activeColor.opacity(0.28)),
                    style: StrokeStyle(lineWidth: thickness * 1.15, lineCap: .round)
                )
                context.stroke(
                    active,
                    with: .conicGradient(
                        Gradient(colors: [WatchTheme.solarpunkChlorophyll, activeColor, WatchTheme.solarpunkPollen]),
                        center: center,
                        angle: .degrees(startDeg)
                    ),
                    style: StrokeStyle(lineWidth: thickness * 0.78, lineCap: .round)
                )

                // Gotícula luminosa na ponta do arco
                let rad = endDeg * .pi / 180.0
                let tip = CGPoint(x: center.x + cos(rad) * trackR, y: center.y + sin(rad) * trackR)
                let haloRect = CGRect(x: tip.x - 6.0, y: tip.y - 6.0, width: 12.0, height: 12.0)
                context.fill(Path(ellipseIn: haloRect), with: .color(activeColor.opacity(0.45)))

                let dropRect = CGRect(x: tip.x - 3.6, y: tip.y - 3.6, width: 7.2, height: 7.2)
                context.fill(Path(ellipseIn: dropRect), with: .color(WatchTheme.solarpunkCream))
                context.stroke(Path(ellipseIn: dropRect), with: .color(WatchTheme.solarpunkBrass), lineWidth: 1.3)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Mini-anel botânico fechado 360° para o trio superior no Modo Bio-Lab 42mm.
struct WatchSolarpunkMiniRingView: View {
    let progress: Double
    let activeColor: Color
    var thickness: CGFloat = 5.0

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        Canvas(rendersAsynchronously: false) { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = side / 2 - thickness * 0.75
            let brassR = max(4, r - thickness * 0.80)

            var innerBrass = Path()
            innerBrass.addArc(center: center, radius: brassR, startAngle: .degrees(0), endAngle: .degrees(360), clockwise: false)
            context.stroke(innerBrass, with: .color(WatchTheme.solarpunkBrass.opacity(0.48)), lineWidth: 0.9)

            var track = Path()
            track.addArc(center: center, radius: r, startAngle: .degrees(-90), endAngle: .degrees(270), clockwise: false)
            context.stroke(track, with: .color(WatchTheme.solarpunkSurfaceElevated), style: StrokeStyle(lineWidth: thickness, lineCap: .round))

            if clamped > 0 {
                let endDeg = -90.0 + 360.0 * clamped
                var active = Path()
                active.addArc(center: center, radius: r, startAngle: .degrees(-90), endAngle: .degrees(endDeg), clockwise: false)
                context.stroke(active, with: .color(activeColor), style: StrokeStyle(lineWidth: thickness, lineCap: .round))

                let rad = endDeg * .pi / 180.0
                let tip = CGPoint(x: center.x + cos(rad) * r, y: center.y + sin(rad) * r)
                let dropRect = CGRect(x: tip.x - 2.3, y: tip.y - 2.3, width: 4.6, height: 4.6)
                context.fill(Path(ellipseIn: dropRect), with: .color(WatchTheme.solarpunkCream))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Dress Watch 1920 para Apple Watch 42mm (Tema Art Déco 1920)

/// Retângulo escalonado compacto Art Déco para cards e pílulas no Apple Watch 42mm.
struct WatchArtDecoSteppedRectangle: InsettableShape, Sendable {
    var step: CGFloat = 4.5
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> WatchArtDecoSteppedRectangle {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard r.width > 0, r.height > 0 else { return Path() }
        let s = min(max(step - insetAmount * 0.2, 1.5), min(r.width, r.height) * 0.28)
        var path = Path()
        path.move(to: CGPoint(x: r.minX + s, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - s, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - s, y: r.minY + s))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY + s))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - s))
        path.addLine(to: CGPoint(x: r.maxX - s, y: r.maxY - s))
        path.addLine(to: CGPoint(x: r.maxX - s, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX + s, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX + s, y: r.maxY - s))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY - s))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + s))
        path.addLine(to: CGPoint(x: r.minX + s, y: r.minY + s))
        path.closeSubpath()
        return path
    }
}

/// Arco Sunburst compacto 270° da Bateria Corporal no Modo Dress Watch 1920 (42mm):
/// raios sunburst em ouro champanhe, filete duplo fino, arco esmaltado e losango dourado na ponta.
struct WatchArtDecoSunburstArcView: View {
    let progress: Double
    let activeColor: Color
    var thickness: CGFloat = 10.0

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        Canvas(rendersAsynchronously: false) { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let trackR = side / 2 - thickness * 0.85
            let innerGoldR = max(6, trackR - thickness * 0.85)
            let outerGoldR = min(side / 2 - 1.5, trackR + thickness * 0.72)
            let startDeg = 135.0
            let sweepDeg = 270.0

            // Raios sunburst finos em ouro champanhe ao redor do mostrador Dress Watch 1920
            let rays = 24
            for idx in 0...rays {
                let frac = Double(idx) / Double(rays)
                let rad = (startDeg + frac * sweepDeg) * .pi / 180.0
                let isMajor = (idx % 4 == 0)
                let r0 = isMajor ? (innerGoldR - 3.0) : innerGoldR
                let r1 = isMajor ? outerGoldR : (outerGoldR - 2.2)
                var ray = Path()
                ray.move(to: CGPoint(x: center.x + cos(rad) * r0, y: center.y + sin(rad) * r0))
                ray.addLine(to: CGPoint(x: center.x + cos(rad) * r1, y: center.y + sin(rad) * r1))
                context.stroke(
                    ray,
                    with: .color(WatchTheme.artDecoGold.opacity(isMajor ? 0.45 : 0.18)),
                    lineWidth: isMajor ? 1.0 : 0.6
                )
            }

            // Filete duplo fino em ouro champanhe (interno e externo)
            var innerArc = Path()
            innerArc.addArc(center: center, radius: innerGoldR, startAngle: .degrees(startDeg), endAngle: .degrees(startDeg + sweepDeg), clockwise: false)
            context.stroke(innerArc, with: .color(WatchTheme.artDecoGold.opacity(0.62)), lineWidth: 1.0)

            var outerArc = Path()
            outerArc.addArc(center: center, radius: outerGoldR, startAngle: .degrees(startDeg), endAngle: .degrees(startDeg + sweepDeg), clockwise: false)
            context.stroke(outerArc, with: .color(WatchTheme.artDecoGold.opacity(0.32)), lineWidth: 0.75)

            // Trilha escura obsidiana
            var track = Path()
            track.addArc(center: center, radius: trackR, startAngle: .degrees(startDeg), endAngle: .degrees(startDeg + sweepDeg), clockwise: false)
            context.stroke(track, with: .color(WatchTheme.artDecoSurfaceElevated), style: StrokeStyle(lineWidth: thickness * 0.72, lineCap: .butt))

            // Arco esmaltado + losango dourado na ponta
            if clamped > 0 {
                let endDeg = startDeg + sweepDeg * clamped
                var active = Path()
                active.addArc(center: center, radius: trackR, startAngle: .degrees(startDeg), endAngle: .degrees(endDeg), clockwise: false)
                context.stroke(active, with: .color(activeColor.opacity(0.24)), style: StrokeStyle(lineWidth: thickness * 1.08, lineCap: .butt))
                context.stroke(
                    active,
                    with: .conicGradient(
                        Gradient(colors: [WatchTheme.artDecoEmerald, activeColor, WatchTheme.artDecoGold]),
                        center: center,
                        angle: .degrees(startDeg)
                    ),
                    style: StrokeStyle(lineWidth: thickness * 0.72, lineCap: .butt)
                )

                // Losango dourado na ponta do valor atual
                let rad = endDeg * .pi / 180.0
                let tip = CGPoint(x: center.x + cos(rad) * trackR, y: center.y + sin(rad) * trackR)
                let d: CGFloat = 4.6
                var diamond = Path()
                diamond.move(to: CGPoint(x: tip.x, y: tip.y - d))
                diamond.addLine(to: CGPoint(x: tip.x + d, y: tip.y))
                diamond.addLine(to: CGPoint(x: tip.x, y: tip.y + d))
                diamond.addLine(to: CGPoint(x: tip.x - d, y: tip.y))
                diamond.closeSubpath()
                context.fill(diamond, with: .color(WatchTheme.artDecoGoldHighlight))
                context.stroke(diamond, with: .color(WatchTheme.artDecoBackground), lineWidth: 1.2)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Mini-anel Sunburst fechado 360° para o trio superior no Modo Dress Watch 1920 (42mm).
struct WatchArtDecoMiniRingView: View {
    let progress: Double
    let activeColor: Color
    var thickness: CGFloat = 5.0

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        Canvas(rendersAsynchronously: false) { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = side / 2 - thickness * 0.75
            let innerGoldR = max(4, r - thickness * 0.80)

            var innerGold = Path()
            innerGold.addArc(center: center, radius: innerGoldR, startAngle: .degrees(0), endAngle: .degrees(360), clockwise: false)
            context.stroke(innerGold, with: .color(WatchTheme.artDecoGold.opacity(0.55)), lineWidth: 0.85)

            var track = Path()
            track.addArc(center: center, radius: r, startAngle: .degrees(-90), endAngle: .degrees(270), clockwise: false)
            context.stroke(track, with: .color(WatchTheme.artDecoSurfaceElevated), style: StrokeStyle(lineWidth: thickness, lineCap: .butt))

            if clamped > 0 {
                let endDeg = -90.0 + 360.0 * clamped
                var active = Path()
                active.addArc(center: center, radius: r, startAngle: .degrees(-90), endAngle: .degrees(endDeg), clockwise: false)
                context.stroke(active, with: .color(activeColor), style: StrokeStyle(lineWidth: thickness, lineCap: .butt))

                let rad = endDeg * .pi / 180.0
                let tip = CGPoint(x: center.x + cos(rad) * r, y: center.y + sin(rad) * r)
                let d: CGFloat = 2.6
                var diamond = Path()
                diamond.move(to: CGPoint(x: tip.x, y: tip.y - d))
                diamond.addLine(to: CGPoint(x: tip.x + d, y: tip.y))
                diamond.addLine(to: CGPoint(x: tip.x, y: tip.y + d))
                diamond.addLine(to: CGPoint(x: tip.x - d, y: tip.y))
                diamond.closeSubpath()
                context.fill(diamond, with: .color(WatchTheme.artDecoGoldHighlight))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Arco 270° da Bateria Corporal no Modo Sunset Surf (42mm): crista de onda turquesa por fora,
/// filete interno em degradê pôr do sol, arco vibrante e sol dourado na ponta.
struct WatchCaliforniaSurfWaveArcView: View {
    let progress: Double
    let activeColor: Color
    var thickness: CGFloat = 10.0

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        Canvas(rendersAsynchronously: false) { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let trackR = side / 2 - thickness * 0.85
            let innerR = max(6, trackR - thickness * 0.85)
            let crestR = min(side / 2 - 2.0, trackR + thickness * 0.70)
            let startDeg = 135.0
            let sweepDeg = 270.0

            // Crista ondulada (onda tubular) acompanhando o arco por fora
            var crest = Path()
            let steps = 90
            for idx in 0...steps {
                let deg = startDeg + sweepDeg * Double(idx) / Double(steps)
                let rad = deg * .pi / 180.0
                let r = crestR + CGFloat(sin(Double(idx) / Double(steps) * 18.0 * .pi)) * 1.3
                let point = CGPoint(x: center.x + cos(rad) * r, y: center.y + sin(rad) * r)
                if idx == 0 { crest.move(to: point) } else { crest.addLine(to: point) }
            }
            context.stroke(crest, with: .color(WatchTheme.californiaSurfTurquoise.opacity(0.45)), lineWidth: 0.9)

            // Filete interno em degradê pôr do sol
            var inner = Path()
            inner.addArc(center: center, radius: innerR, startAngle: .degrees(startDeg), endAngle: .degrees(startDeg + sweepDeg), clockwise: false)
            context.stroke(
                inner,
                with: .conicGradient(
                    Gradient(colors: [WatchTheme.californiaSurfTurquoise, WatchTheme.californiaSurfMustard, WatchTheme.californiaSurfOrange, WatchTheme.californiaSurfCoral]),
                    center: center,
                    angle: .degrees(startDeg)
                ),
                lineWidth: 1.0
            )

            var track = Path()
            track.addArc(center: center, radius: trackR, startAngle: .degrees(startDeg), endAngle: .degrees(startDeg + sweepDeg), clockwise: false)
            context.stroke(track, with: .color(WatchTheme.californiaSurfSurfaceElevated), style: StrokeStyle(lineWidth: thickness * 0.72, lineCap: .round))

            if clamped > 0 {
                let endDeg = startDeg + sweepDeg * clamped
                var active = Path()
                active.addArc(center: center, radius: trackR, startAngle: .degrees(startDeg), endAngle: .degrees(endDeg), clockwise: false)
                context.stroke(active, with: .color(activeColor.opacity(0.24)), style: StrokeStyle(lineWidth: thickness * 1.08, lineCap: .round))
                context.stroke(
                    active,
                    with: .conicGradient(
                        Gradient(colors: [WatchTheme.californiaSurfTurquoise, activeColor, WatchTheme.californiaSurfMustard]),
                        center: center,
                        angle: .degrees(startDeg)
                    ),
                    style: StrokeStyle(lineWidth: thickness * 0.72, lineCap: .round)
                )

                // Sol dourado na ponta do valor atual
                let rad = endDeg * .pi / 180.0
                let tip = CGPoint(x: center.x + cos(rad) * trackR, y: center.y + sin(rad) * trackR)
                let r: CGFloat = 3.6
                for idx in 0..<8 {
                    let a = Double(idx) / 8.0 * 2.0 * .pi
                    var ray = Path()
                    ray.move(to: CGPoint(x: tip.x + cos(a) * r * 1.4, y: tip.y + sin(a) * r * 1.4))
                    ray.addLine(to: CGPoint(x: tip.x + cos(a) * r * 1.9, y: tip.y + sin(a) * r * 1.9))
                    context.stroke(ray, with: .color(WatchTheme.californiaSurfMustard), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
                }
                let disc = Path(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r, width: r * 2, height: r * 2))
                context.fill(disc, with: .color(WatchTheme.californiaSurfMustard))
                context.stroke(disc, with: .color(WatchTheme.californiaSurfBackground), lineWidth: 1.0)
            }
        }
        .accessibilityHidden(true)
    }
}

extension View {
    func watchGlassCard(
        tint: Color? = nil,
        cornerRadius: CGFloat = WatchTheme.Radius.card,
        isSelected: Bool = false,
        retroStripe: Bool = false
    ) -> some View {
        modifier(WatchGlassSurface(tint: tint, cornerRadius: cornerRadius, isSelected: isSelected, retroStripe: retroStripe))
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
