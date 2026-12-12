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
    }

    // Cores do tema 8-Bit no Watch
    static let eightBitBackground = Color(hex: Hex.eightBitBackground)
    static let eightBitSurface = Color(hex: Hex.eightBitSurface)
    static let eightBitSurfaceElevated = Color(hex: Hex.eightBitSurfaceElevated)
    static let eightBitBorder = Color(hex: Hex.eightBitBorder)
    static let eightBitOutline = Color(hex: Hex.eightBitOutline)

    /// Fonte pixelada `Silkscreen-Regular` para números principais no modo 8-Bit do Watch (sem UIKit).
    static func pixelNumberFont(size: CGFloat, relativeTo textStyle: Font.TextStyle = .title2) -> Font {
        .custom("Silkscreen-Regular", size: size, relativeTo: textStyle)
    }

    static func batteryColor(for level: Int, isEightBit: Bool) -> Color {
        guard isEightBit else { return batteryColor(for: level) }
        switch level {
        case 70...: return Color(hex: Hex.eightBitGreenHP)
        case 40..<70: return Color(hex: Hex.eightBitGoldXP)
        default: return Color(hex: Hex.eightBitCoralAlert)
        }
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
        case 40..<70: return "Moderada"
        default: return "Recuperar"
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

        var label: String {
            switch self {
            case .rest: return "Repouso"
            case .low: return "Baixo"
            case .medium: return "Moderado"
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

private struct WatchEightBitThemeEnvironmentKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    var watchEightBitTheme: Bool {
        get { self[WatchEightBitThemeEnvironmentKey.self] }
        set { self[WatchEightBitThemeEnvironmentKey.self] = newValue }
    }
}

/// Fundo OLED com brilho ambiente sutil saindo do topo na cor semântica da tela
/// (`topOpacity` no topo → `#000000` puro na base), aplicado via `.containerBackground(for: .navigation)`.
/// No tema 8-Bit usa fundo sólido `#0C0F1A` sem gradiente suave.
struct WatchAmbientBackground: View {
    @Environment(\.watchEightBitTheme) private var isEightBit

    let accent: Color
    var secondary: Color? = nil
    var topOpacity: Double = 0.24

    var body: some View {
        if isEightBit {
            WatchTheme.eightBitBackground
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

    var tint: Color? = nil
    var cornerRadius: CGFloat = WatchTheme.Radius.card
    var isSelected: Bool = false

    func body(content: Content) -> some View {
        if isEightBit {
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

extension View {
    func watchGlassCard(
        tint: Color? = nil,
        cornerRadius: CGFloat = WatchTheme.Radius.card,
        isSelected: Bool = false
    ) -> some View {
        modifier(WatchGlassSurface(tint: tint, cornerRadius: cornerRadius, isSelected: isSelected))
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
