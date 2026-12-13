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
    static let sandMuted = Color(.sRGB, red: 0xC9 / 255.0, green: 0xBB / 255.0, blue: 0xA8 / 255.0, opacity: 1.0)
    /// Contorno marrom das ilustrações; tinta do texto sobre a areia.
    static let woodInk = Color(.sRGB, red: 0x3B / 255.0, green: 0x24 / 255.0, blue: 0x16 / 255.0, opacity: 1.0)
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

// MARK: - Fundo de Tela (brilho do pôr do sol + linhas onduladas 70s)

struct CaliforniaSurfSunsetBackground: View {
    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .radialGradient(
                    Gradient(colors: [
                        CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.13),
                        CaliforniaSurfPaletteTokens.mustard.opacity(0.04),
                        Color.clear
                    ]),
                    center: CGPoint(x: size.width * 0.5, y: 0),
                    startRadius: 0,
                    endRadius: max(size.width, 1) * 1.05
                )
            )

            // Ondas horizontais finíssimas (0.025) alternando laranja, mostarda e turquesa.
            let colors = [
                CaliforniaSurfPaletteTokens.sunsetOrange,
                CaliforniaSurfPaletteTokens.mustard,
                CaliforniaSurfPaletteTokens.turquoise
            ]
            let wavelength: CGFloat = 140
            let amplitude: CGFloat = 4
            var y: CGFloat = 20
            var row = 0
            while y < size.height + amplitude {
                let phase = Double(row) * 0.9
                var wave = Path()
                var x: CGFloat = 0
                wave.move(to: CGPoint(x: 0, y: y + sin(phase) * amplitude))
                while x < size.width {
                    x = min(x + 6, size.width)
                    wave.addLine(to: CGPoint(x: x, y: y + sin(Double(x / wavelength) * 2.0 * Double.pi + phase) * amplitude))
                }
                context.stroke(wave, with: .color(colors[row % 3].opacity(0.025)), lineWidth: 1.4)
                y += 30
                row += 1
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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

// MARK: - 1. Home: 3 Anéis Onda Tubular (Esforço, Bateria, Sono)

/// Mostrador de onda tubular retrô: crista ondulada turquesa em volta da trilha, anel interno fino
/// em degradê pôr do sol, arco vibrante e um sol dourado `#F7B538` na ponta do valor atual.
struct CaliforniaSurfTubeRingView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let progress: Double?
    let gradientColors: [Color]
    let displayValue: String

    var body: some View {
        let clamped = progress.map { min(max($0, 0.04), 1.0) } ?? 0.0
        let hasValue = progress != nil
        let startColor = gradientColors.first ?? CaliforniaSurfPaletteTokens.turquoise
        let endColor = gradientColors.last ?? startColor

        ZStack {
            // Medalhão + borda dupla + sombra estritamente no fundo
            Circle()
                .fill(theme.surface)
                .shadow(color: theme.cardShadow.color, radius: 10, x: 0, y: 4)
                .overlay(
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.10), Color.clear],
                                center: .bottom,
                                startRadius: 4,
                                endRadius: 64
                            )
                        )
                )
                .overlay(
                    Circle()
                        .strokeBorder(CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.55), lineWidth: 1.1)
                )
                .overlay(
                    Circle()
                        .inset(by: 3.0)
                        .strokeBorder(CaliforniaSurfPaletteTokens.turquoise.opacity(0.26), lineWidth: 0.7)
                )

            Canvas(rendersAsynchronously: false) { context, size in
                let side = min(size.width, size.height)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let trackR = side * 0.375
                let innerR = side * 0.295
                let crestR = side * 0.442

                // Crista da onda tubular: contorno ondulado (12 cristas) em volta da trilha
                var crest = Path()
                let steps = 144
                for idx in 0...steps {
                    let t = Double(idx) / Double(steps) * 2.0 * Double.pi
                    let r = crestR + CGFloat(sin(t * 12.0)) * side * 0.012
                    let point = CGPoint(x: center.x + CGFloat(cos(t)) * r, y: center.y + CGFloat(sin(t)) * r)
                    if idx == 0 { crest.move(to: point) } else { crest.addLine(to: point) }
                }
                crest.closeSubpath()
                context.stroke(crest, with: .color(CaliforniaSurfPaletteTokens.turquoise.opacity(0.30)), lineWidth: 0.9)

                // Anel interno fino em degradê pôr do sol
                var inner = Path()
                inner.addArc(center: center, radius: innerR, startAngle: .degrees(0), endAngle: .degrees(360), clockwise: false)
                context.stroke(
                    inner,
                    with: .conicGradient(
                        Gradient(colors: [
                            CaliforniaSurfPaletteTokens.coral.opacity(0.75),
                            CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.75),
                            CaliforniaSurfPaletteTokens.mustard.opacity(0.75),
                            CaliforniaSurfPaletteTokens.turquoise.opacity(0.75),
                            CaliforniaSurfPaletteTokens.coral.opacity(0.75)
                        ]),
                        center: center,
                        angle: .degrees(-90)
                    ),
                    lineWidth: 1.4
                )

                // Trilha
                var track = Path()
                track.addArc(center: center, radius: trackR, startAngle: .degrees(-90), endAngle: .degrees(270), clockwise: false)
                context.stroke(track, with: .color(theme.ringTrack), style: StrokeStyle(lineWidth: 7.0, lineCap: .round))

                // Arco vibrante + sol dourado na ponta do valor atual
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

                    context.stroke(active, with: .color(endColor.opacity(0.22)), style: StrokeStyle(lineWidth: 11.0, lineCap: .round))
                    context.stroke(
                        active,
                        with: .conicGradient(
                            Gradient(stops: [
                                .init(color: startColor, location: 0.0),
                                .init(color: endColor, location: CGFloat(clamped))
                            ]),
                            center: center,
                            angle: .degrees(-90)
                        ),
                        style: StrokeStyle(lineWidth: 6.8, lineCap: .round)
                    )

                    let tipRad = endDeg * Double.pi / 180.0
                    let tip = CGPoint(x: center.x + cos(tipRad) * trackR, y: center.y + sin(tipRad) * trackR)
                    CaliforniaSurfSunMarker.drawSun(in: context, at: tip, radius: 4.6)
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.46, dampingFraction: 0.84), value: clamped)

            Text(displayValue)
                .vitalFont(.ringValue)
                .foregroundStyle(CaliforniaSurfPaletteTokens.sand)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .contentTransition(.numericText())
                .padding(.horizontal, 14)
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

/// Arco de Idade Biológica como um horizonte de pôr do sol 70s: faixas concêntricas sutis ao fundo,
/// arco turquesa → ouro → coral, sol dourado marcando `0.0` no topo e um sol-ponteiro no delta atual.
struct CaliforniaSurfSolarHorizonArcView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let deltaYears: Double
    let formattedDelta: String
    let subtitleUppercase: String
    var arcDiameter: CGFloat = 244

    private let startDegrees: Double = 135.0
    private let sweepDegrees: Double = 270.0

    private var indicatorAngleFromTop: Double {
        let clamped = min(max(deltaYears, -10.0), 10.0)
        return (clamped / 10.0) * (sweepDegrees / 2.0)
    }

    var body: some View {
        let ringRadius = arcDiameter * 0.40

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
                        endRadius: arcDiameter * 0.58
                    )
                )
                .frame(width: arcDiameter + 46, height: arcDiameter + 46)
                .allowsHitTesting(false)

            Canvas(rendersAsynchronously: false) { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2 + 8)
                let outerR = ringRadius + 18.0
                let endDegrees = startDegrees + sweepDegrees

                // 1. Faixas concêntricas do sol listrado 70s ao fundo
                let bands: [(CGFloat, Color)] = [
                    (ringRadius * 0.52, CaliforniaSurfPaletteTokens.coral.opacity(0.10)),
                    (ringRadius * 0.64, CaliforniaSurfPaletteTokens.sunsetOrange.opacity(0.10)),
                    (ringRadius * 0.76, CaliforniaSurfPaletteTokens.mustard.opacity(0.09)),
                    (outerR - 3.0, CaliforniaSurfPaletteTokens.turquoise.opacity(0.10)),
                    (outerR + 4.0, CaliforniaSurfPaletteTokens.turquoise.opacity(0.06))
                ]
                for (radius, color) in bands {
                    var band = Path()
                    band.addArc(center: center, radius: radius, startAngle: .degrees(startDegrees), endAngle: .degrees(endDegrees), clockwise: false)
                    context.stroke(band, with: .color(color), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                }

                // 2. Trilho + arco turquesa-ouro vibrante
                var arc = Path()
                arc.addArc(center: center, radius: ringRadius, startAngle: .degrees(startDegrees), endAngle: .degrees(endDegrees), clockwise: false)
                context.stroke(arc, with: .color(theme.arcTrack), style: StrokeStyle(lineWidth: 15.5, lineCap: .round))
                context.stroke(arc, with: .color(CaliforniaSurfPaletteTokens.turquoise.opacity(0.16)), style: StrokeStyle(lineWidth: 21.0, lineCap: .round))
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
                    style: StrokeStyle(lineWidth: 14.5, lineCap: .round)
                )

                // 3. Sol dourado sobre a linha do horizonte marcando 0.0 no topo
                let sunCenter = CGPoint(x: center.x, y: center.y - (outerR + 10.0))
                for (dy, color) in [(CGFloat(6.5), CaliforniaSurfPaletteTokens.sunsetOrange), (CGFloat(9.0), CaliforniaSurfPaletteTokens.turquoise)] {
                    var horizon = Path()
                    horizon.move(to: CGPoint(x: sunCenter.x - 15, y: sunCenter.y + dy))
                    horizon.addLine(to: CGPoint(x: sunCenter.x + 15, y: sunCenter.y + dy))
                    context.stroke(horizon, with: .color(color.opacity(0.85)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                }
                CaliforniaSurfSunMarker.drawSun(in: context, at: sunCenter, radius: 4.4)
            }

            // 4. Sol-ponteiro na posição exata do delta
            CaliforniaSurfSunMarker(size: 26, core: theme.biologyAccentColor(for: deltaYears))
                .offset(y: -ringRadius)
                .rotationEffect(.degrees(indicatorAngleFromTop))
                .offset(y: 8)
                .animation(
                    reduceMotion ? nil : .spring(response: 0.50, dampingFraction: 0.82),
                    value: indicatorAngleFromTop
                )

            // 5. Leitura central arredondada
            VStack(spacing: 4) {
                CaliforniaSurfBadge(text: "HORIZONTE • VITALIDADE", accent: CaliforniaSurfPaletteTokens.mustard)

                Text(formattedDelta)
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.biologyHeroNumberGradient(for: deltaYears))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
                    .contentTransition(.numericText())

                Text(subtitleUppercase)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(CaliforniaSurfPaletteTokens.sandMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .offset(y: 14)
        }
        .frame(width: arcDiameter, height: arcDiameter + 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Diferença da Idade Biológica: \(formattedDelta) \(subtitleUppercase)")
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

// MARK: - 6. Activity: Balão Surf Shack Retrô (`SURF COACH • RESUMO SEMANAL`)

/// Balão creme-areia com borda dupla (laranja pôr do sol por fora, turquesa por dentro) e faixa tripla no topo.
/// Mesma geometria do balão Solarpunk, então o rabo aponta para o Coach pelo mesmo `tailTipOffset`.
struct CaliforniaSurfShackBubbleView<Content: View>: View {
    var tailFraction: Double = 0.30
    @ViewBuilder var content: () -> Content

    static func tailTipOffset(width: CGFloat, tailFraction: Double = 0.30) -> CGFloat {
        SolarpunkGreenhouseBubbleView<EmptyView>.tailTipOffset(width: width, tailFraction: tailFraction)
    }

    var body: some View {
        let shape = SolarpunkGreenhouseBubbleShape(cornerRadius: 18, tailFraction: tailFraction)

        content()
            .padding(.horizontal, 16)
            .padding(.top, 17)
            .padding(.bottom, 25)
            .background {
                ZStack(alignment: .top) {
                    shape
                        .fill(CaliforniaSurfPaletteTokens.sand)
                        .shadow(color: Color.black.opacity(0.42), radius: 12, x: 0, y: 5)
                    // Filete turquesa interno: faixa de 4.5pt recortada pela forma e coberta por areia até 3pt.
                    shape
                        .stroke(CaliforniaSurfPaletteTokens.turquoise.opacity(0.85), lineWidth: 9)
                        .clipShape(shape)
                    shape
                        .stroke(CaliforniaSurfPaletteTokens.sand, lineWidth: 6)
                        .clipShape(shape)
                    shape
                        .stroke(CaliforniaSurfPaletteTokens.sunsetOrange, lineWidth: 2.4)
                    CaliforniaSurfStripes(stripeHeight: 2.4, spacing: 1.4)
                        .padding(.horizontal, 22)
                        .padding(.top, 8)
                }
                .allowsHitTesting(false)
            }
    }
}
