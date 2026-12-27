import SwiftUI

// MARK: - Paleta Auxiliar Solarpunk Bio-Lab

enum SolarpunkPaletteTokens {
    static let background = Color(.sRGB, red: 0x0B / 255.0, green: 0x17 / 255.0, blue: 0x12 / 255.0, opacity: 1.0)
    static let surface = Color(.sRGB, red: 0x13 / 255.0, green: 0x24 / 255.0, blue: 0x1C / 255.0, opacity: 1.0)
    static let surfaceElevated = Color(.sRGB, red: 0x1A / 255.0, green: 0x31 / 255.0, blue: 0x26 / 255.0, opacity: 1.0)
    static let brass = Color(.sRGB, red: 0xC8 / 255.0, green: 0x8A / 255.0, blue: 0x3E / 255.0, opacity: 1.0)
    static let chlorophyll = Color(.sRGB, red: 0x34 / 255.0, green: 0xD3 / 255.0, blue: 0x99 / 255.0, opacity: 1.0)
    static let pollen = Color(.sRGB, red: 0xFB / 255.0, green: 0xBF / 255.0, blue: 0x24 / 255.0, opacity: 1.0)
    static let dew = Color(.sRGB, red: 0x38 / 255.0, green: 0xBD / 255.0, blue: 0xF8 / 255.0, opacity: 1.0)
    static let terracotta = Color(.sRGB, red: 0xE8 / 255.0, green: 0x6A / 255.0, blue: 0x4A / 255.0, opacity: 1.0)
    static let creamInk = Color(.sRGB, red: 0xF3 / 255.0, green: 0xF7 / 255.0, blue: 0xF2 / 255.0, opacity: 1.0)
}

// MARK: - Camada de Fundo e Moldura Botânica Solarpunk (Sombra estritamente em .background)

/// Card botânico de estufa: musgo translúcido escuro `#13241C`, borda fina em latão escovado `#C88A3E` (`1.2pt`, opacidade `0.55`),
/// cantos suaves (`cornerRadius: 18`), sombra restrita ao `.background` (nunca sobre textos) e micro-ornamentos nos vértices superiores.
struct SolarpunkCardBackground: View {
    let surface: Color
    var borderColor: Color = SolarpunkPaletteTokens.brass.opacity(0.55)
    var tintOverlay: Color? = nil
    var cornerRadius: CGFloat = 18
    var borderLineWidth: CGFloat = 1.2
    var shadowColor: Color = Color(.sRGB, red: 0x02 / 255.0, green: 0x0A / 255.0, blue: 0x07 / 255.0, opacity: 0.44)
    var showCornerOrnaments: Bool = true
    var ornamentColor: Color = SolarpunkPaletteTokens.brass.opacity(0.68)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            // Sombra restrita exclusivamente à forma de fundo (jamais aplicada ao container com textos/ícones)
            shape
                .fill(surface)
                .shadow(color: shadowColor, radius: 10, x: 0, y: 4)

            // Brilho vítreo solar difuso muito sutil no topo do card
            shape.fill(
                LinearGradient(
                    stops: [
                        .init(color: SolarpunkPaletteTokens.creamInk.opacity(0.055), location: 0.0),
                        .init(color: SolarpunkPaletteTokens.chlorophyll.opacity(0.02), location: 0.35),
                        .init(color: Color.clear, location: 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )

            if let tintOverlay {
                shape.fill(
                    LinearGradient(
                        colors: [tintOverlay, tintOverlay.opacity(0.0)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }

            // Borda fina em latão/cobre escovado
            shape.strokeBorder(borderColor, lineWidth: borderLineWidth)

            if showCornerOrnaments {
                SolarpunkTopCornerOrnaments(
                    cornerRadius: cornerRadius,
                    color: ornamentColor
                )
            }
        }
        .allowsHitTesting(false)
    }
}

/// Micro-ornamentos geométricos/folha discretos nos vértices superiores do card Solarpunk.
struct SolarpunkTopCornerOrnaments: View {
    let cornerRadius: CGFloat
    let color: Color

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            guard size.width > 56, size.height > 36 else { return }
            let inset: CGFloat = 6.5
            let arm: CGFloat = 9.0
            let r = min(max(cornerRadius - inset, 4), 11)

            // Vértice superior esquerdo: arco botânico sutil + pequeno broto em gota
            var leftCorner = Path()
            leftCorner.move(to: CGPoint(x: inset, y: inset + arm))
            leftCorner.addLine(to: CGPoint(x: inset, y: inset + r))
            leftCorner.addQuadCurve(
                to: CGPoint(x: inset + r, y: inset),
                control: CGPoint(x: inset, y: inset)
            )
            leftCorner.addLine(to: CGPoint(x: inset + arm, y: inset))

            // Vértice superior direito espelhado
            var rightCorner = Path()
            rightCorner.move(to: CGPoint(x: size.width - inset - arm, y: inset))
            rightCorner.addLine(to: CGPoint(x: size.width - inset - r, y: inset))
            rightCorner.addQuadCurve(
                to: CGPoint(x: size.width - inset, y: inset + r),
                control: CGPoint(x: size.width - inset, y: inset)
            )
            rightCorner.addLine(to: CGPoint(x: size.width - inset, y: inset + arm))

            let stroke = StrokeStyle(lineWidth: 0.9, lineCap: .round, lineJoin: .round)
            context.stroke(leftCorner, with: .color(color), style: stroke)
            context.stroke(rightCorner, with: .color(color), style: stroke)

            // Minúscula pétala/ponto de latão em cada vértice superior
            let dotSize: CGFloat = 2.4
            let leftDot = CGRect(x: inset + 3.2, y: inset + 3.2, width: dotSize, height: dotSize)
            let rightDot = CGRect(x: size.width - inset - 3.2 - dotSize, y: inset + 3.2, width: dotSize, height: dotSize)
            context.fill(Path(ellipseIn: leftDot), with: .color(color.opacity(0.85)))
            context.fill(Path(ellipseIn: rightDot), with: .color(color.opacity(0.85)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Micro-badge botânico para cabeçalhos Solarpunk (latão fino + broto luminoso).
struct SolarpunkBioBadge: View {
    let text: String
    var accent: Color = SolarpunkPaletteTokens.chlorophyll

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(accent)
                .frame(width: 5, height: 5)
            Text(text)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .tracking(0.85)
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background {
            Capsule(style: .continuous)
                .fill(accent.opacity(0.11))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(SolarpunkPaletteTokens.brass.opacity(0.55), lineWidth: 0.9)
                )
        }
    }
}

// MARK: - 2. Home: Provetas / Pipetas Graduadas de Vidro (Monitor de Saúde 2×3)

/// Substitui a barra vertical no Monitor de Saúde 2×3 por um tubo cilíndrico de vidro translúcido
/// com marcações finas de graduação lateral em latão, líquido bio-luminescente até o valor atual
/// e menisco luminoso brilhante no topo do líquido.
struct SolarpunkGraduatedPipetteView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPosition: Double?
    let tint: Color

    var body: some View {
        let totalWidth: CGFloat = 24
        let totalHeight: CGFloat = 78
        let tubeWidth: CGFloat = 14
        let tubeHeight: CGFloat = 72
        let clamped = normalizedPosition.map { min(max($0, 0.10), 0.92) }

        ZStack(alignment: .center) {
            HStack(alignment: .center, spacing: 2.5) {
                // Corpo cilíndrico da proveta de vidro
                ZStack(alignment: .bottom) {
                    // Vidro translúcido escuro + sombra suave apenas na camada de fundo
                    RoundedRectangle(cornerRadius: tubeWidth * 0.48, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(.sRGB, red: 0x09 / 255.0, green: 0x14 / 255.0, blue: 0x10 / 255.0, opacity: 0.92),
                                    Color(.sRGB, red: 0x12 / 255.0, green: 0x26 / 255.0, blue: 0x1E / 255.0, opacity: 0.78)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: tubeWidth, height: tubeHeight)

                    // Faixa sutil da zona ótima (25%–75% de referência pessoal 60d) dentro do vidro
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(SolarpunkPaletteTokens.brass.opacity(0.11))
                        .frame(width: tubeWidth - 4, height: tubeHeight * 0.42)
                        .offset(y: -tubeHeight * 0.28)

                    // Líquido bio-luminescente preenchendo até o valor atual + menisco luminoso no topo
                    if let level = clamped {
                        let innerHeight = tubeHeight - 6
                        let fillH = max(10, innerHeight * level)

                        ZStack(alignment: .top) {
                            // Coluna de líquido luminoso
                            RoundedRectangle(cornerRadius: (tubeWidth - 4) * 0.48, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        stops: [
                                            .init(color: tint.opacity(0.95), location: 0.0),
                                            .init(color: tint.opacity(0.72), location: 0.55),
                                            .init(color: tint.opacity(0.45), location: 1.0)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(width: tubeWidth - 4, height: fillH)

                            // Menisco luminoso brilhante no topo do líquido
                            Ellipse()
                                .fill(
                                    LinearGradient(
                                        colors: [SolarpunkPaletteTokens.creamInk.opacity(0.96), tint],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(width: tubeWidth - 3.2, height: 4.5)
                                .overlay(
                                    Ellipse()
                                        .strokeBorder(SolarpunkPaletteTokens.creamInk.opacity(0.85), lineWidth: 0.8)
                                )
                                .offset(y: -1.0)
                        }
                        .padding(.bottom, 3)
                        .animation(
                            reduceMotion ? nil : .spring(response: 0.44, dampingFraction: 0.82),
                            value: level
                        )
                    }

                    // Reflexo especular vertical do vidro à esquerda
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.32), Color.white.opacity(0.06)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 2.0, height: tubeHeight - 14)
                        .offset(x: -(tubeWidth * 0.24), y: -7)

                    // Contorno de vidro + aro superior e base de latão escovado
                    RoundedRectangle(cornerRadius: tubeWidth * 0.48, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    SolarpunkPaletteTokens.brass.opacity(0.78),
                                    Color.white.opacity(0.28),
                                    SolarpunkPaletteTokens.brass.opacity(0.72)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.15
                        )
                        .frame(width: tubeWidth, height: tubeHeight)

                    // Bocal de latão superior da pipeta
                    Capsule()
                        .fill(SolarpunkPaletteTokens.brass.opacity(0.85))
                        .frame(width: tubeWidth + 2, height: 2.4)
                        .offset(y: -(tubeHeight - 1.5))
                }
                .frame(width: tubeWidth, height: tubeHeight)

                // Marcações finas de graduação lateral (estilo proveta graduada de bio-lab)
                VStack(spacing: 0) {
                    ForEach(0..<9, id: \.self) { idx in
                        let isMajor = (idx % 2 == 0)
                        HStack(spacing: 0) {
                            Capsule()
                                .fill(
                                    isMajor
                                        ? SolarpunkPaletteTokens.brass.opacity(0.82)
                                        : SolarpunkPaletteTokens.brass.opacity(0.42)
                                )
                                .frame(width: isMajor ? 5.5 : 3.2, height: isMajor ? 1.1 : 0.8)
                            Spacer(minLength: 0)
                        }
                        if idx < 8 {
                            Spacer(minLength: 0)
                        }
                    }
                }
                .frame(width: 6, height: tubeHeight - 12)
            }
        }
        .frame(width: totalWidth, height: totalHeight)
        .accessibilityHidden(true)
    }
}

// MARK: - 3. Barra Orgânica de Progresso (Metas Diárias, Fatores de Biologia & Stress)

struct SolarpunkOrganicProgressBarView: View {
    @Environment(\.vitalTheme) private var theme
    let progress: Double
    let tint: Color
    var endTint: Color? = nil
    var height: CGFloat = 6
    var targetFraction: Double? = nil

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        let secondTint = endTint ?? SolarpunkPaletteTokens.pollen

        GeometryReader { geo in
            let w = geo.size.width
            let fillW = max(clamped > 0 ? height + 2 : 0, w * clamped)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(theme.ringTrack)
                    .frame(height: height)
                    .overlay(
                        Capsule()
                            .strokeBorder(SolarpunkPaletteTokens.brass.opacity(0.32), lineWidth: 0.75)
                    )

                if clamped > 0 {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [tint, secondTint],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: fillW, height: height)

                    // Pequeno brilho de gotícula na extremidade da barra
                    Circle()
                        .fill(SolarpunkPaletteTokens.creamInk.opacity(0.92))
                        .frame(width: max(3, height - 1.5), height: max(3, height - 1.5))
                        .offset(x: max(1, fillW - height + 0.5))
                }

                if let targetFraction {
                    Capsule()
                        .fill(SolarpunkPaletteTokens.brass)
                        .frame(width: 1.8, height: height + 4)
                        .offset(x: w * min(max(targetFraction, 0), 1) - 0.9)
                }
            }
            .frame(height: targetFraction != nil ? height + 4 : height)
        }
        .frame(height: targetFraction != nil ? height + 4 : height)
    }
}

// MARK: - 4. Biology: Arco Botânico / Celular Luminoso (Halo Clorofila + Trilho Latão Graduado)

struct SolarpunkBiologyArcView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let deltaYears: Double
    var metrics: BiologicalAgeGaugeMetrics = .hero

    var body: some View {
        let accent = theme.biologyAccentColor(for: deltaYears)
        let ringRadius = metrics.radius
        let lineWidth = metrics.lineWidth
        let startDegrees = metrics.startDegrees
        let sweepDegrees = metrics.sweepDegrees
        let indicatorAngle = metrics.indicatorAngle(for: deltaYears)

        ZStack {
            // Halo celular/clorofila orgânico atrás do arco
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: SolarpunkPaletteTokens.chlorophyll.opacity(0.20), location: 0.0),
                            .init(color: accent.opacity(0.10), location: 0.50),
                            .init(color: Color.clear, location: 1.0)
                        ],
                        center: .center,
                        startRadius: 12,
                        endRadius: metrics.arcDiameter * 0.58
                    )
                )
                .frame(width: metrics.arcDiameter + 44, height: metrics.arcDiameter + 44)
                .allowsHitTesting(false)

            Canvas(rendersAsynchronously: false) { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let innerEdge = ringRadius - lineWidth / 2
                let outerEdge = ringRadius + lineWidth / 2
                // Anel de latão interno colado ao traço e anel externo graduado na margem de ornamentos
                let innerBrassR = innerEdge - 3
                let outerBrassR = outerEdge + 9

                func ringPath(_ radius: CGFloat) -> Path {
                    var path = Path()
                    path.addArc(
                        center: center,
                        radius: radius,
                        startAngle: .degrees(startDegrees),
                        endAngle: .degrees(startDegrees + sweepDegrees),
                        clockwise: false
                    )
                    return path
                }

                // Anéis concêntricos finos de latão (corte celular botânico)
                context.stroke(ringPath(innerBrassR), with: .color(SolarpunkPaletteTokens.brass.opacity(0.42)), lineWidth: 1.1)
                context.stroke(ringPath(outerBrassR), with: .color(SolarpunkPaletteTokens.brass.opacity(0.26)), lineWidth: 0.9)

                // Trilho translúcido + arco orgânico bio-luminescente com gradiente botânico
                let bgArc = ringPath(ringRadius)
                context.stroke(bgArc, with: .color(theme.arcTrack), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                context.stroke(
                    bgArc,
                    with: .color(accent.opacity(0.22)),
                    style: StrokeStyle(lineWidth: lineWidth + 4, lineCap: .round)
                )
                context.stroke(
                    bgArc,
                    with: .conicGradient(
                        Gradient(stops: [
                            .init(color: SolarpunkPaletteTokens.dew, location: 0.0),
                            .init(color: SolarpunkPaletteTokens.chlorophyll, location: 0.36),
                            .init(color: SolarpunkPaletteTokens.pollen, location: 0.62),
                            .init(color: SolarpunkPaletteTokens.terracotta, location: 0.78),
                            .init(color: SolarpunkPaletteTokens.dew, location: 1.0)
                        ]),
                        center: center,
                        angle: .degrees(startDegrees)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth - 1, lineCap: .round)
                )

                // Graduação radial em latão na margem externa (32 divisões botânicas)
                let ticks = 32
                for idx in 0...ticks where idx != ticks / 2 {
                    let rad = (startDegrees + Double(idx) / Double(ticks) * sweepDegrees) * .pi / 180.0
                    let isMajor = (idx % 4 == 0)
                    let tIn = isMajor ? outerEdge + 3 : outerEdge + 5.5

                    var tick = Path()
                    tick.move(to: CGPoint(x: center.x + cos(rad) * tIn, y: center.y + sin(rad) * tIn))
                    tick.addLine(to: CGPoint(x: center.x + cos(rad) * outerBrassR, y: center.y + sin(rad) * outerBrassR))

                    let col = isMajor ? SolarpunkPaletteTokens.brass.opacity(0.75) : SolarpunkPaletteTokens.brass.opacity(0.32)
                    context.stroke(tick, with: .color(col), style: StrokeStyle(lineWidth: isMajor ? 1.1 : 0.75, lineCap: .round))
                }
            }

            // Marcador 0.0 em creme contido dentro da espessura do trilho
            Capsule()
                .fill(SolarpunkPaletteTokens.creamInk)
                .frame(width: 2.5, height: 14)
                .offset(y: -ringRadius)

            // Orbe gotícula luminosa cravada na posição exata do delta
            ZStack {
                Circle()
                    .fill(accent.opacity(0.34))
                    .frame(width: 24, height: 24)
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [SolarpunkPaletteTokens.creamInk, accent],
                            center: UnitPoint(x: 0.35, y: 0.30),
                            startRadius: 1,
                            endRadius: 9
                        )
                    )
                    .frame(width: 15, height: 15)
                    .overlay(
                        Circle()
                            .strokeBorder(SolarpunkPaletteTokens.brass, lineWidth: 1.6)
                    )
            }
            .offset(y: -ringRadius)
            .rotationEffect(.degrees(indicatorAngle))
            .animation(
                reduceMotion ? nil : .spring(response: 0.52, dampingFraction: 0.80),
                value: indicatorAngle
            )
        }
    }
}

// MARK: - 5. Biology: Barra de Ritmo de Envelhecimento (Gradiente Orgânico de Vitalidade)

struct SolarpunkVitalityPaceBarView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPace: Double
    let paceColor: Color

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let dotSize: CGFloat = 15
            let usable = max(1, w - dotSize)
            let dotX = usable * min(max(normalizedPace, 0.0), 1.0)

            ZStack(alignment: .leading) {
                // Canaleta de vidro e latão com gradiente orgânico contínuo
                Capsule()
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: SolarpunkPaletteTokens.dew, location: 0.0),
                                .init(color: SolarpunkPaletteTokens.chlorophyll, location: 0.42),
                                .init(color: SolarpunkPaletteTokens.pollen, location: 0.72),
                                .init(color: SolarpunkPaletteTokens.terracotta, location: 1.0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 8)
                    .overlay(
                        Capsule()
                            .strokeBorder(SolarpunkPaletteTokens.brass.opacity(0.60), lineWidth: 1.0)
                    )

                // Marcador central 1.0x em latão/marfim
                Capsule()
                    .fill(SolarpunkPaletteTokens.creamInk.opacity(0.90))
                    .frame(width: 2, height: 12)
                    .offset(x: (w / 2.0) - 1.0)

                // Indicador gotícula luminosa com aro de latão
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [SolarpunkPaletteTokens.creamInk, paceColor],
                            center: UnitPoint(x: 0.35, y: 0.32),
                            startRadius: 0.5,
                            endRadius: 8
                        )
                    )
                    .frame(width: dotSize, height: dotSize)
                    .overlay(
                        Circle()
                            .strokeBorder(SolarpunkPaletteTokens.brass, lineWidth: 1.8)
                    )
                    .offset(x: dotX)
                    .animation(
                        reduceMotion ? nil : .spring(response: 0.44, dampingFraction: 0.82),
                        value: normalizedPace
                    )
            }
            .frame(height: dotSize)
        }
        .frame(height: 15)
    }
}
