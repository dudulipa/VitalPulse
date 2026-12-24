import SwiftUI

// MARK: - Paleta Auxiliar Califórnia Surf 70 (Índigo Crepúsculo, Pôr do Sol, Mostarda, Turquesa, Palmeira & Areia)

enum CaliforniaSurfPaletteTokens {
    static let twilight = Color(.sRGB, red: 0x16 / 255.0, green: 0x12 / 255.0, blue: 0x21 / 255.0, opacity: 1.0)
    static let sunsetOrange = Color(.sRGB, red: 0xFF / 255.0, green: 0x6B / 255.0, blue: 0x35 / 255.0, opacity: 1.0)
    static let mustard = Color(.sRGB, red: 0xF7 / 255.0, green: 0xB5 / 255.0, blue: 0x38 / 255.0, opacity: 1.0)
    static let sunHighlight = Color(.sRGB, red: 0xFF / 255.0, green: 0xD2 / 255.0, blue: 0x7A / 255.0, opacity: 1.0)
    static let turquoise = Color(.sRGB, red: 0x2E / 255.0, green: 0xC4 / 255.0, blue: 0xB6 / 255.0, opacity: 1.0)
    static let palm = Color(.sRGB, red: 0x34 / 255.0, green: 0xD3 / 255.0, blue: 0x99 / 255.0, opacity: 1.0)
    static let coral = Color(.sRGB, red: 0xFF / 255.0, green: 0x5A / 255.0, blue: 0x36 / 255.0, opacity: 1.0)
    /// Creme areia: texto principal e interior do balão do Coach.
    static let sand = Color(.sRGB, red: 0xFA / 255.0, green: 0xF3 / 255.0, blue: 0xE6 / 255.0, opacity: 1.0)
}

// MARK: - Faixa Tripla 70s (laranja, mostarda, turquesa — as listras das pranchas retrô)

struct CaliforniaSurfStripes: View {
    var stripeHeight: CGFloat = 2.5
    var spacing: CGFloat = 1.5

    var body: some View {
        VStack(spacing: spacing) {
            Capsule().fill(CaliforniaSurfPaletteTokens.sunsetOrange).frame(height: stripeHeight)
            Capsule().fill(CaliforniaSurfPaletteTokens.mustard).frame(height: stripeHeight)
            Capsule().fill(CaliforniaSurfPaletteTokens.turquoise).frame(height: stripeHeight)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Sol Dourado 70s (ponta dos anéis, ponteiros e pontos dos gráficos)

/// Disco mostarda com raios curtos e contorno índigo; `core` pinta um miolo com a cor do dado.
struct CaliforniaSurfSunMarker: View {
    var size: CGFloat = 14
    var core: Color? = nil

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, canvasSize in
            Self.drawSun(
                in: context,
                at: CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2),
                radius: size * 0.27,
                core: core
            )
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// Os raios vão até `1.85 × radius`: um sol de raio `r` ocupa `3.7 × r`.
    static func drawSun(in context: GraphicsContext, at c: CGPoint, radius r: CGFloat, core: Color? = nil) {
        for idx in 0..<8 {
            let angle = Double(idx) / 8.0 * 2.0 * Double.pi
            var ray = Path()
            ray.move(to: CGPoint(x: c.x + cos(angle) * r * 1.38, y: c.y + sin(angle) * r * 1.38))
            ray.addLine(to: CGPoint(x: c.x + cos(angle) * r * 1.85, y: c.y + sin(angle) * r * 1.85))
            context.stroke(
                ray,
                with: .color(CaliforniaSurfPaletteTokens.mustard),
                style: StrokeStyle(lineWidth: max(1.0, r * 0.30), lineCap: .round)
            )
        }

        let disc = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        context.fill(
            disc,
            with: .linearGradient(
                Gradient(colors: [CaliforniaSurfPaletteTokens.sunHighlight, CaliforniaSurfPaletteTokens.mustard]),
                startPoint: CGPoint(x: c.x, y: c.y - r),
                endPoint: CGPoint(x: c.x, y: c.y + r)
            )
        )
        context.stroke(disc, with: .color(CaliforniaSurfPaletteTokens.twilight), lineWidth: max(1.0, r * 0.22))

        if let core {
            let cr = r * 0.42
            context.fill(Path(ellipseIn: CGRect(x: c.x - cr, y: c.y - cr, width: cr * 2, height: cr * 2)), with: .color(core))
        }
    }
}

// MARK: - Moldura Retrô Surf 1970 (Sombra estritamente em .background)

/// Card de pôster de surf 70s: ameixa-ardósia quente, cantos arredondados, borda dupla fina
/// (laranja pôr do sol por fora, turquesa por dentro) e a faixa tripla sobre a borda superior.
struct CaliforniaSurfCardBackground: View {
    let surface: Color
    var borderColor: Color = CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.42)
    var tintOverlay: Color? = nil
    var cornerRadius: CGFloat = 18
    var shadowColor: Color = Color.black.opacity(0.5)
    var showStripes: Bool = true

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack(alignment: .topLeading) {
            shape
                .fill(surface)
                .shadow(color: shadowColor, radius: 12, x: 0, y: 5)

            // Brilho quente de fim de tarde no topo do card
            shape.fill(
                LinearGradient(
                    colors: [CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.06), Color.clear],
                    startPoint: .top,
                    endPoint: .center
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

            shape.strokeBorder(borderColor, lineWidth: 1.1)
            shape
                .inset(by: 3.0)
                .strokeBorder(CaliforniaSurfPaletteTokens.turquoise.opacity(0.22), lineWidth: 0.8)

            if showStripes {
                // Centrada na borda superior: invade no máximo ~5pt o card, abaixo do padding do conteúdo.
                CaliforniaSurfStripes(stripeHeight: 2.2, spacing: 1.3)
                    .frame(width: 38)
                    .offset(x: max(cornerRadius, 12) + 4, y: -4.6)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Micro-badge Surf Report

struct CaliforniaSurfBadge: View {
    let text: String
    var accent: Color = CaliforniaSurfPaletteTokens.sunsetOrange

    var body: some View {
        HStack(spacing: 5) {
            CaliforniaSurfStripes(stripeHeight: 1.6, spacing: 1.0)
                .frame(width: 10)
            Text(text)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .tracking(0.9)
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background {
            Capsule(style: .continuous)
                .fill(accent.opacity(0.12))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(CaliforniaSurfPaletteTokens.mustard.opacity(0.55), lineWidth: 0.9)
                )
        }
    }
}

// MARK: - 2. Home: Monitor de Saúde (2×3) → Medidor de Maré / Quilha de Prancha

/// Quilha vertical com zonas quentes nas pontas, faixa central turquesa-esmeralda (a faixa ideal),
/// marcas de maré dos dois lados e um sol dourado na altura da leitura atual.
struct CaliforniaSurfTideGaugeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPosition: Double?
    let tint: Color

    var body: some View {
        let finWidth: CGFloat = 13
        let finHeight: CGFloat = 72
        let clamped = normalizedPosition.map { min(max($0, 0.06), 0.94) }

        HStack(spacing: 2.5) {
            tideTicks(isLeft: true, height: finHeight - 10)

            ZStack {
                Capsule()
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: CaliforniaSurfPaletteTokens.coral.opacity(0.85), location: 0.0),
                                .init(color: CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.70), location: 0.14),
                                .init(color: CaliforniaSurfPaletteTokens.mustard.opacity(0.45), location: 0.27),
                                .init(color: CaliforniaSurfPaletteTokens.turquoise.opacity(0.80), location: 0.37),
                                .init(color: CaliforniaSurfPaletteTokens.palm.opacity(0.85), location: 0.50),
                                .init(color: CaliforniaSurfPaletteTokens.turquoise.opacity(0.80), location: 0.63),
                                .init(color: CaliforniaSurfPaletteTokens.mustard.opacity(0.45), location: 0.73),
                                .init(color: CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.70), location: 0.86),
                                .init(color: CaliforniaSurfPaletteTokens.coral.opacity(0.85), location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                // Linha d'água: contorno da faixa ideal
                Capsule()
                    .strokeBorder(CaliforniaSurfPaletteTokens.sand.opacity(0.55), lineWidth: 0.8)
                    .frame(width: finWidth - 4, height: finHeight * 0.30)

                Capsule()
                    .strokeBorder(CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.80), lineWidth: 1.1)

                if let level = clamped {
                    let usableH = finHeight - 14
                    CaliforniaSurfSunMarker(size: 17, core: tint)
                        .offset(y: usableH / 2 - usableH * level)
                        .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.84), value: level)
                }
            }
            .frame(width: finWidth, height: finHeight)

            tideTicks(isLeft: false, height: finHeight - 10)
        }
        .frame(width: 28, height: 78)
        .accessibilityHidden(true)
    }

    private func tideTicks(isLeft: Bool, height: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { idx in
                let isCenter = (idx == 3)
                let isMajor = (idx == 0 || idx == 3 || idx == 6)
                HStack(spacing: 0) {
                    if isLeft { Spacer(minLength: 0) }
                    Capsule()
                        .fill(
                            isCenter
                                ? CaliforniaSurfPaletteTokens.turquoise
                                : CaliforniaSurfPaletteTokens.mustard.opacity(isMajor ? 0.62 : 0.32)
                        )
                        .frame(width: isCenter ? 5.5 : (isMajor ? 4.2 : 2.6), height: isCenter ? 1.4 : 1.0)
                    if !isLeft { Spacer(minLength: 0) }
                }
                if idx < 6 { Spacer(minLength: 0) }
            }
        }
        .frame(width: 6, height: height)
    }
}

// MARK: - 3. Barra de Progresso com Listras Retrô (Metas, Pilares de Biologia & Stress)

/// Listras diagonais de prancha 70s desenhadas sobre o preenchimento.
struct CaliforniaSurfDiagonalStripesShape: Shape {
    var spacing: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        var path = Path()
        var x = rect.minX - rect.height
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += spacing
        }
        return path
    }
}

struct CaliforniaSurfStripedProgressBarView: View {
    @Environment(\.vitalTheme) private var theme
    let progress: Double
    let tint: Color
    var endTint: Color? = nil
    var height: CGFloat = 5.5
    var targetFraction: Double? = nil

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        let secondTint = endTint ?? CaliforniaSurfPaletteTokens.mustard

        GeometryReader { geo in
            let w = geo.size.width
            let fillW = max(clamped > 0 ? height + 2 : 0, w * clamped)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(theme.ringTrack)
                    .frame(height: height)
                    .overlay(
                        Capsule()
                            .strokeBorder(CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.35), lineWidth: 0.7)
                    )

                if clamped > 0 {
                    Capsule()
                        .fill(LinearGradient(colors: [tint, secondTint], startPoint: .leading, endPoint: .trailing))
                        .frame(width: fillW, height: height)
                        .overlay(
                            CaliforniaSurfDiagonalStripesShape(spacing: 6)
                                .stroke(Color.white.opacity(0.22), lineWidth: 1.5)
                        )
                        .clipShape(Capsule())
                }

                if let targetFraction {
                    Capsule()
                        .fill(CaliforniaSurfPaletteTokens.mustard)
                        .frame(width: 1.6, height: height + 4)
                        .offset(x: w * min(max(targetFraction, 0), 1) - 0.8)
                }
            }
            .frame(height: max(height + 4, 10))
        }
        .frame(height: max(height + 4, 10))
    }
}

// MARK: - 4. Biology: Horizonte Solar Anos 70

/// Arco de Idade Biológica como um horizonte de pôr do sol 70s: faixas listradas na margem externa,
/// arco turquesa → ouro → coral, solzinho dourado logo acima de `0.0` e um sol-ponteiro no delta atual.
struct CaliforniaSurfSolarHorizonArcView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let deltaYears: Double
    var metrics: BiologicalAgeGaugeMetrics = .hero

    var body: some View {
        let ringRadius = metrics.radius
        let lineWidth = metrics.lineWidth
        let startDegrees = metrics.startDegrees
        let endDegrees = metrics.startDegrees + metrics.sweepDegrees
        let indicatorAngle = metrics.indicatorAngle(for: deltaYears)

        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.16), location: 0.0),
                            .init(color: CaliforniaSurfPaletteTokens.mustard.opacity(0.07), location: 0.50),
                            .init(color: Color.clear, location: 1.0)
                        ],
                        center: .center,
                        startRadius: 12,
                        endRadius: metrics.arcDiameter * 0.58
                    )
                )
                .frame(width: metrics.arcDiameter + 46, height: metrics.arcDiameter + 46)
                .allowsHitTesting(false)

            Canvas(rendersAsynchronously: false) { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let outerEdge = ringRadius + lineWidth / 2

                // 1. Faixas listradas do sol 70s na margem externa do traço
                let bands: [(CGFloat, Color)] = [
                    (outerEdge + 3.5, CaliforniaSurfPaletteTokens.mustard.opacity(0.16)),
                    (outerEdge + 7.0, CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.13)),
                    (outerEdge + 10.5, CaliforniaSurfPaletteTokens.coral.opacity(0.10))
                ]
                for (radius, color) in bands {
                    var band = Path()
                    band.addArc(center: center, radius: radius, startAngle: .degrees(startDegrees), endAngle: .degrees(endDegrees), clockwise: false)
                    context.stroke(band, with: .color(color), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                }

                // 2. Trilho + arco turquesa-ouro vibrante
                var arc = Path()
                arc.addArc(center: center, radius: ringRadius, startAngle: .degrees(startDegrees), endAngle: .degrees(endDegrees), clockwise: false)
                context.stroke(arc, with: .color(theme.arcTrack), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                context.stroke(arc, with: .color(CaliforniaSurfPaletteTokens.turquoise.opacity(0.16)), style: StrokeStyle(lineWidth: lineWidth + 4, lineCap: .round))
                context.stroke(
                    arc,
                    with: .conicGradient(
                        Gradient(stops: [
                            .init(color: CaliforniaSurfPaletteTokens.turquoise, location: 0.0),
                            .init(color: CaliforniaSurfPaletteTokens.palm, location: 0.20),
                            .init(color: CaliforniaSurfPaletteTokens.mustard, location: 0.375),
                            .init(color: CaliforniaSurfPaletteTokens.sunsetOrange, location: 0.56),
                            .init(color: CaliforniaSurfPaletteTokens.coral, location: 0.75),
                            .init(color: CaliforniaSurfPaletteTokens.turquoise, location: 1.0)
                        ]),
                        center: center,
                        angle: .degrees(startDegrees)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth - 1, lineCap: .round)
                )

                // 3. Solzinho dourado discreto logo acima do trilho marcando 0.0
                CaliforniaSurfSunMarker.drawSun(in: context, at: CGPoint(x: center.x, y: center.y - (outerEdge + 6.5)), radius: 3.6)
            }

            // 4. Sol-ponteiro na posição exata do delta
            CaliforniaSurfSunMarker(size: 26, core: theme.biologyAccentColor(for: deltaYears))
                .offset(y: -ringRadius)
                .rotationEffect(.degrees(indicatorAngle))
                .animation(
                    reduceMotion ? nil : .spring(response: 0.50, dampingFraction: 0.82),
                    value: indicatorAngle
                )
        }
    }
}

// MARK: - 5. Biology: Ritmo de Envelhecimento com Indicador Solar

struct CaliforniaSurfSunPaceBarView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPace: Double
    let paceColor: Color

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let sunSize: CGFloat = 20
            let usable = max(1, w - sunSize)
            let offsetX = usable * min(max(normalizedPace, 0.0), 1.0)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: CaliforniaSurfPaletteTokens.turquoise, location: 0.0),
                                .init(color: CaliforniaSurfPaletteTokens.palm, location: 0.38),
                                .init(color: CaliforniaSurfPaletteTokens.mustard, location: 0.68),
                                .init(color: CaliforniaSurfPaletteTokens.coral, location: 1.0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 7)
                    .overlay(
                        Capsule()
                            .strokeBorder(CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.70), lineWidth: 0.9)
                    )

                // Marcador central 1.0x em areia
                Capsule()
                    .fill(CaliforniaSurfPaletteTokens.sand)
                    .frame(width: 1.8, height: 13)
                    .offset(x: (w / 2.0) - 0.9)

                CaliforniaSurfSunMarker(size: sunSize, core: paceColor)
                    .offset(x: offsetX)
                    .animation(
                        reduceMotion ? nil : .spring(response: 0.44, dampingFraction: 0.84),
                        value: normalizedPace
                    )
            }
            .frame(height: sunSize)
        }
        .frame(height: 20)
    }
}
