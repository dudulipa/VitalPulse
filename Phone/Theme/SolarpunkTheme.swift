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
    static let greenhousePaper = Color(.sRGB, red: 0xF6 / 255.0, green: 0xF7 / 255.0, blue: 0xF1 / 255.0, opacity: 1.0)
    static let botanicalInk = Color(.sRGB, red: 0x15 / 255.0, green: 0x28 / 255.0, blue: 0x1F / 255.0, opacity: 1.0)
    static let antiqueBrassInk = Color(.sRGB, red: 0x8A / 255.0, green: 0x56 / 255.0, blue: 0x1B / 255.0, opacity: 1.0)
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

/// ViewModifier dedicado para cards Solarpunk Bio-Lab (`cornerRadius: 18`, borda latão `#C88A3E` `1.2pt` @ `0.55`).
struct SolarpunkCardModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    var fillColor: Color? = nil
    var tintBorder: Color? = nil
    var horizontalPadding: CGFloat = Theme.Spacing.md
    var verticalPadding: CGFloat = Theme.Spacing.md
    var cornerRadius: CGFloat = 18

    func body(content: Content) -> some View {
        let surface = fillColor ?? theme.surface
        let resolvedBorder = tintBorder ?? SolarpunkPaletteTokens.brass.opacity(0.55)
        content
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                SolarpunkCardBackground(
                    surface: surface,
                    borderColor: resolvedBorder,
                    cornerRadius: cornerRadius,
                    borderLineWidth: 1.2,
                    shadowColor: theme.cardShadow.color,
                    showCornerOrnaments: true
                )
            }
    }
}

/// Textura orgânica de vidro/estufa e folhagem em baixíssima opacidade (`0.03`) sobre o fundo `#0B1712`.
struct SolarpunkConservatoryBackground: View {
    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            // 1. Arcos sutis de cúpula de vidro de estufa (opacidade 0.03)
            var arches = Path()
            let colWidth: CGFloat = max(84, size.width / 4.0)
            var x: CGFloat = 0
            while x <= size.width + colWidth {
                arches.move(to: CGPoint(x: x, y: 0))
                arches.addLine(to: CGPoint(x: x, y: size.height))
                x += colWidth
            }
            var y: CGFloat = 96
            while y < size.height + 160 {
                arches.move(to: CGPoint(x: 0, y: y))
                arches.addQuadCurve(
                    to: CGPoint(x: size.width, y: y),
                    control: CGPoint(x: size.width * 0.5, y: y - 54)
                )
                y += 148
            }
            context.stroke(arches, with: .color(SolarpunkPaletteTokens.brass.opacity(0.03)), lineWidth: 0.75)

            // 2. Nervuras botânicas orgânicas ultrafinas (opacidade 0.028)
            var veins = Path()
            let spacing: CGFloat = 68
            var offset: CGFloat = -size.height * 0.4
            while offset < size.width + size.height * 0.4 {
                veins.move(to: CGPoint(x: offset, y: 0))
                veins.addCurve(
                    to: CGPoint(x: offset + 110, y: size.height),
                    control1: CGPoint(x: offset + 48, y: size.height * 0.34),
                    control2: CGPoint(x: offset - 18, y: size.height * 0.68)
                )
                offset += spacing
            }
            context.stroke(veins, with: .color(SolarpunkPaletteTokens.chlorophyll.opacity(0.028)), lineWidth: 0.6)
        }
        .ignoresSafeArea()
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

// MARK: - 1. Home: Anéis de Crescimento Botânico (trilho de latão concêntrico + arco luminoso + gotícula na ponta)

struct SolarpunkBotanicalRingView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let progress: Double?
    let gradientColors: [Color]
    let displayValue: String

    var body: some View {
        let clamped = progress.map { min(max($0, 0.04), 1.0) } ?? 0.0
        let hasValue = progress != nil
        let startColor = gradientColors.first ?? SolarpunkPaletteTokens.chlorophyll
        let endColor = gradientColors.last ?? startColor

        ZStack {
            // Medalhão circular em musgo escuro + borda latão + sombra estritamente no fundo
            Circle()
                .fill(theme.surface)
                .shadow(color: theme.cardShadow.color, radius: 10, x: 0, y: 4)
                .overlay(
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [endColor.opacity(0.10), Color.clear],
                                center: .center,
                                startRadius: 4,
                                endRadius: 54
                            )
                        )
                )
                .overlay(
                    Circle()
                        .strokeBorder(SolarpunkPaletteTokens.brass.opacity(0.55), lineWidth: 1.2)
                )

            // Anéis de crescimento botânico + trilho concêntrico fino de latão + arco orgânico + gotícula brilhante
            Canvas(rendersAsynchronously: false) { context, size in
                let side = min(size.width, size.height)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let trackR = side * 0.38
                let brassInnerR = side * 0.305
                let brassOuterR = side * 0.44

                // Anéis finos concêntricos de latão (estética anéis de crescimento / astrolábio botânico)
                var innerBrass = Path()
                innerBrass.addArc(center: center, radius: brassInnerR, startAngle: .degrees(0), endAngle: .degrees(360), clockwise: false)
                context.stroke(innerBrass, with: .color(SolarpunkPaletteTokens.brass.opacity(0.42)), lineWidth: 1.0)

                var outerHairline = Path()
                outerHairline.addArc(center: center, radius: brassOuterR, startAngle: .degrees(0), endAngle: .degrees(360), clockwise: false)
                context.stroke(outerHairline, with: .color(SolarpunkPaletteTokens.brass.opacity(0.22)), style: StrokeStyle(lineWidth: 0.75, dash: [2.5, 4.0]))

                // Trilha translúcida do anel
                var track = Path()
                track.addArc(center: center, radius: trackR, startAngle: .degrees(-90), endAngle: .degrees(270), clockwise: false)
                context.stroke(track, with: .color(theme.ringTrack), style: StrokeStyle(lineWidth: 7.5, lineCap: .round))

                // Arco orgânico luminoso + gotícula brilhante na ponta
                if hasValue && clamped > 0 {
                    let endDeg = -90.0 + 360.0 * clamped
                    var active = Path()
                    active.addArc(
                        center: center,
                        radius: trackR,
                        startAngle: .degrees(-90),
                        endAngle: .degrees(endDeg),
                        clockwise: false
                    )

                    // Halo bio-luminescente suave atrás do arco
                    context.stroke(
                        active,
                        with: .color(endColor.opacity(0.26)),
                        style: StrokeStyle(lineWidth: 12.0, lineCap: .round)
                    )

                    context.stroke(
                        active,
                        with: .conicGradient(
                            Gradient(colors: [startColor, endColor, startColor]),
                            center: center,
                            angle: .degrees(-90)
                        ),
                        style: StrokeStyle(lineWidth: 7.5, lineCap: .round)
                    )

                    // Gotícula brilhante na ponta do arco
                    let tipRad = endDeg * .pi / 180.0
                    let tip = CGPoint(x: center.x + cos(tipRad) * trackR, y: center.y + sin(tipRad) * trackR)
                    let haloRect = CGRect(x: tip.x - 6.0, y: tip.y - 6.0, width: 12.0, height: 12.0)
                    context.fill(Path(ellipseIn: haloRect), with: .color(endColor.opacity(0.45)))

                    let dropRect = CGRect(x: tip.x - 3.6, y: tip.y - 3.6, width: 7.2, height: 7.2)
                    context.fill(Path(ellipseIn: dropRect), with: .color(SolarpunkPaletteTokens.creamInk))
                    context.stroke(Path(ellipseIn: dropRect), with: .color(endColor), lineWidth: 1.4)
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.82), value: clamped)

            // Valor percentual central nítido
            Text(displayValue)
                .vitalFont(.ringValue)
                .foregroundStyle(theme.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .contentTransition(.numericText())
                .padding(.horizontal, 14)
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
    let formattedDelta: String
    let subtitleUppercase: String
    var arcDiameter: CGFloat = 240

    private let startDegrees: Double = 135.0
    private let sweepDegrees: Double = 270.0

    private var indicatorAngleFromTop: Double {
        let clamped = min(max(deltaYears, -10.0), 10.0)
        return (clamped / 10.0) * (sweepDegrees / 2.0)
    }

    var body: some View {
        let accent = theme.biologyAccentColor(for: deltaYears)
        let ringRadius = arcDiameter * 0.405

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
                        endRadius: arcDiameter * 0.58
                    )
                )
                .frame(width: arcDiameter + 44, height: arcDiameter + 44)
                .allowsHitTesting(false)

            Canvas(rendersAsynchronously: false) { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2 + 6)
                let outerBrassR = ringRadius + 15.5
                let innerBrassR = ringRadius - 14.5

                // Anéis concêntricos finos de latão (corte celular botânico)
                var innerRing = Path()
                innerRing.addArc(
                    center: center,
                    radius: innerBrassR,
                    startAngle: .degrees(startDegrees),
                    endAngle: .degrees(startDegrees + sweepDegrees),
                    clockwise: false
                )
                context.stroke(innerRing, with: .color(SolarpunkPaletteTokens.brass.opacity(0.42)), lineWidth: 1.1)

                var outerRing = Path()
                outerRing.addArc(
                    center: center,
                    radius: outerBrassR,
                    startAngle: .degrees(startDegrees),
                    endAngle: .degrees(startDegrees + sweepDegrees),
                    clockwise: false
                )
                context.stroke(outerRing, with: .color(SolarpunkPaletteTokens.brass.opacity(0.26)), lineWidth: 0.9)

                // Trilho translúcido do arco principal
                var bgArc = Path()
                bgArc.addArc(
                    center: center,
                    radius: ringRadius,
                    startAngle: .degrees(startDegrees),
                    endAngle: .degrees(startDegrees + sweepDegrees),
                    clockwise: false
                )
                context.stroke(bgArc, with: .color(theme.arcTrack), style: StrokeStyle(lineWidth: 16, lineCap: .round))

                // Arco orgânico bio-luminescente completo com gradiente botânico
                context.stroke(
                    bgArc,
                    with: .color(accent.opacity(0.22)),
                    style: StrokeStyle(lineWidth: 22, lineCap: .round)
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
                    style: StrokeStyle(lineWidth: 15, lineCap: .round)
                )

                // Graduação radial em latão ao redor do arco (32 divisões botânicas)
                let ticks = 32
                for idx in 0...ticks {
                    let frac = Double(idx) / Double(ticks)
                    let rad = (startDegrees + frac * sweepDegrees) * .pi / 180.0
                    let isCenter = (idx == ticks / 2)
                    let isMajor = (idx % 4 == 0)
                    let tIn = isCenter ? (innerBrassR - 3) : (isMajor ? outerBrassR - 5.5 : outerBrassR - 3.0)
                    let tOut = isCenter ? (outerBrassR + 3.5) : outerBrassR

                    var tick = Path()
                    tick.move(to: CGPoint(x: center.x + cos(rad) * tIn, y: center.y + sin(rad) * tIn))
                    tick.addLine(to: CGPoint(x: center.x + cos(rad) * tOut, y: center.y + sin(rad) * tOut))

                    let col = isCenter
                        ? SolarpunkPaletteTokens.creamInk
                        : (isMajor ? SolarpunkPaletteTokens.brass.opacity(0.75) : SolarpunkPaletteTokens.brass.opacity(0.32))
                    context.stroke(tick, with: .color(col), style: StrokeStyle(lineWidth: isCenter ? 1.8 : (isMajor ? 1.1 : 0.75), lineCap: .round))
                }
            }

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
            .rotationEffect(.degrees(indicatorAngleFromTop))
            .offset(y: 6)
            .animation(
                reduceMotion ? nil : .spring(response: 0.52, dampingFraction: 0.80),
                value: indicatorAngleFromTop
            )

            // Leitura central elegante em creme-marfim / clorofila
            VStack(spacing: 4) {
                SolarpunkBioBadge(text: "BIO-LAB • VITALIDADE", accent: accent)

                Text(formattedDelta)
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.biologyHeroNumberGradient(for: deltaYears))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
                    .contentTransition(.numericText())

                Text(subtitleUppercase)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .offset(y: 12)
        }
        .frame(width: arcDiameter, height: arcDiameter + 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Diferença da Idade Biológica: \(formattedDelta) \(subtitleUppercase)")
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

// MARK: - 6. Activity: Balão Estufa de Vidro & Latão (`BIO-COACH • RESUMO DA SEMANA`)

struct SolarpunkGreenhouseBubbleShape: Shape {
    var cornerRadius: CGFloat = 18
    var tailFraction: Double = 0.30
    var tailHeight: CGFloat = 12
    var tailWidth: CGFloat = 20

    func path(in rect: CGRect) -> Path {
        let bodyMaxY = rect.maxY - tailHeight
        let r = min(cornerRadius, min(rect.width, bodyMaxY) * 0.32)
        let clampedCenter = min(
            max(rect.minX + rect.width * CGFloat(tailFraction), rect.minX + r + tailWidth),
            rect.maxX - r - tailWidth
        )
        let tailLeft = clampedCenter - tailWidth * 0.46
        let tailRight = clampedCenter + tailWidth * 0.54
        let tailTipX = clampedCenter - tailWidth * 0.14

        var path = Path()
        path.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: bodyMaxY - r))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: bodyMaxY), control: CGPoint(x: rect.maxX, y: bodyMaxY))

        // Ponta orgânica apontando para o Bio-Coach
        path.addLine(to: CGPoint(x: tailRight, y: bodyMaxY))
        path.addQuadCurve(
            to: CGPoint(x: tailTipX, y: rect.maxY),
            control: CGPoint(x: tailRight - 4, y: bodyMaxY + tailHeight * 0.72)
        )
        path.addQuadCurve(
            to: CGPoint(x: tailLeft, y: bodyMaxY),
            control: CGPoint(x: tailLeft + 2, y: bodyMaxY + tailHeight * 0.65)
        )

        path.addLine(to: CGPoint(x: rect.minX + r, y: bodyMaxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: bodyMaxY - r), control: CGPoint(x: rect.minX, y: bodyMaxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

/// Balão Estufa de Vidro & Latão: interior creme-botânico `#F6F7F1`, borda dupla fina em latão `#C88A3E`,
/// ponta apontando para o Bio-Coach e sombra estritamente na camada de fundo.
struct SolarpunkGreenhouseBubbleView<Content: View>: View {
    var tailFraction: Double = 0.30
    @ViewBuilder var content: () -> Content

    static func tailTipOffset(width: CGFloat, tailFraction: Double = 0.30) -> CGFloat {
        let r: CGFloat = 18
        let tailWidth: CGFloat = 20
        let center = min(max(width * CGFloat(tailFraction), r + tailWidth), width - r - tailWidth)
        return center - tailWidth * 0.14
    }

    var body: some View {
        let shape = SolarpunkGreenhouseBubbleShape(cornerRadius: 18, tailFraction: tailFraction)
        let innerShape = RoundedRectangle(cornerRadius: 14.5, style: .continuous)

        content()
            .padding(.horizontal, 16)
            .padding(.top, 13)
            .padding(.bottom, 25)
            .background {
                ZStack {
                    shape
                        .fill(SolarpunkPaletteTokens.greenhousePaper)
                        .shadow(color: Color.black.opacity(0.42), radius: 12, x: 0, y: 5)

                    // Borda externa fina em latão escovado `#C88A3E`
                    shape
                        .stroke(SolarpunkPaletteTokens.brass, lineWidth: 1.5)

                    // Borda interna dupla fina em latão (estética placa botânica)
                    innerShape
                        .strokeBorder(SolarpunkPaletteTokens.brass.opacity(0.42), lineWidth: 0.8)
                        .padding(.horizontal, 3.5)
                        .padding(.top, 3.5)
                        .padding(.bottom, 15.5)
                }
                .allowsHitTesting(false)
            }
    }
}
