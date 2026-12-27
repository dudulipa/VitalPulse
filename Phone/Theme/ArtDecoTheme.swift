import SwiftUI

// MARK: - Paleta Auxiliar Art Déco 1920 (Obsidiana, Ouro Champanhe, Esmeralda Pavão, Safira & Marfim)

enum ArtDecoPaletteTokens {
    static let background = Color(.sRGB, red: 0x09 / 255.0, green: 0x09 / 255.0, blue: 0x0C / 255.0, opacity: 1.0)
    static let surface = Color(.sRGB, red: 0x12 / 255.0, green: 0x13 / 255.0, blue: 0x19 / 255.0, opacity: 1.0)
    static let surfaceElevated = Color(.sRGB, red: 0x1A / 255.0, green: 0x1C / 255.0, blue: 0x25 / 255.0, opacity: 1.0)

    static let champagneGold = Color(.sRGB, red: 0xD4 / 255.0, green: 0xAF / 255.0, blue: 0x37 / 255.0, opacity: 1.0)
    static let goldHighlight = Color(.sRGB, red: 0xF3 / 255.0, green: 0xDE / 255.0, blue: 0x8A / 255.0, opacity: 1.0)
    static let emeraldDeep = Color(.sRGB, red: 0x0D / 255.0, green: 0x94 / 255.0, blue: 0x88 / 255.0, opacity: 1.0)
    static let emeraldBright = Color(.sRGB, red: 0x2D / 255.0, green: 0xD4 / 255.0, blue: 0xBF / 255.0, opacity: 1.0)
    static let sapphireBright = Color(.sRGB, red: 0x60 / 255.0, green: 0xA5 / 255.0, blue: 0xFA / 255.0, opacity: 1.0)
    static let amberGold = Color(.sRGB, red: 0xF5 / 255.0, green: 0x9E / 255.0, blue: 0x0B / 255.0, opacity: 1.0)
    static let crimson = Color(.sRGB, red: 0xD6 / 255.0, green: 0x45 / 255.0, blue: 0x50 / 255.0, opacity: 1.0)
    static let ivory = Color(.sRGB, red: 0xF5 / 255.0, green: 0xEF / 255.0, blue: 0xE0 / 255.0, opacity: 1.0)
    static let obsidianInk = Color(.sRGB, red: 0x0C / 255.0, green: 0x0C / 255.0, blue: 0x12 / 255.0, opacity: 1.0)
}

// MARK: - Formas Geométricas Art Déco (`ArtDecoSteppedRectangle` & `ArtDecoDiamondShape`)

/// Retângulo clássico Art Déco 1920 com canto recortado em degrau interno (`step`),
/// compatível com `InsettableShape` para `.strokeBorder(...)` limpo em filete duplo.
struct ArtDecoSteppedRectangle: InsettableShape, Sendable {
    var step: CGFloat = 7
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> ArtDecoSteppedRectangle {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard r.width > 0, r.height > 0 else { return Path() }
        let s = min(max(step - insetAmount * 0.25, 2), min(r.width, r.height) * 0.30)

        var path = Path()
        // Topo esquerdo após degrau -> topo direito antes do degrau
        path.move(to: CGPoint(x: r.minX + s, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - s, y: r.minY))
        // Degrau interno superior direito
        path.addLine(to: CGPoint(x: r.maxX - s, y: r.minY + s))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY + s))
        // Lado direito -> degrau interno inferior direito
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - s))
        path.addLine(to: CGPoint(x: r.maxX - s, y: r.maxY - s))
        path.addLine(to: CGPoint(x: r.maxX - s, y: r.maxY))
        // Base -> degrau interno inferior esquerdo
        path.addLine(to: CGPoint(x: r.minX + s, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX + s, y: r.maxY - s))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY - s))
        // Lado esquerdo -> degrau interno superior esquerdo
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + s))
        path.addLine(to: CGPoint(x: r.minX + s, y: r.minY + s))
        path.closeSubpath()
        return path
    }
}

/// Losango geométrico simétrico Art Déco (usado em ponteiros, marcadores de gráfico e coroas de moldura).
struct ArtDecoDiamondShape: InsettableShape, Sendable {
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> ArtDecoDiamondShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard r.width > 0, r.height > 0 else { return Path() }
        var path = Path()
        path.move(to: CGPoint(x: r.midX, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        path.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.midY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Camada de Fundo e Moldura Escalonada Art Déco (Sombra estritamente em .background)

/// Moldura Art Déco 1920 sobre `#121319`:
/// - `ArtDecoSteppedRectangle(step: 7)` com sombra estritamente no fundo (nunca sobre textos)
/// - Filete duplo em ouro champanhe `#D4AF37` (externo `1pt` + interno recuado `3pt` em baixa opacidade)
/// - Micro-losango dourado no topo central
struct ArtDecoCardBackground: View {
    let surface: Color
    var borderColor: Color = ArtDecoPaletteTokens.champagneGold.opacity(0.68)
    var tintOverlay: Color? = nil
    var step: CGFloat = 7
    var borderLineWidth: CGFloat = 1.0
    var shadowColor: Color = Color(.sRGB, red: 0, green: 0, blue: 0, opacity: 0.54)
    var showTopDiamond: Bool = true
    var diamondColor: Color = ArtDecoPaletteTokens.champagneGold

    var body: some View {
        let outerShape = ArtDecoSteppedRectangle(step: step)
        let innerShape = ArtDecoSteppedRectangle(step: max(step - 1.5, 4), insetAmount: 3.0)

        ZStack {
            // Sombra restrita exclusivamente à forma de fundo (jamais aplicada ao container com textos/ícones)
            outerShape
                .fill(surface)
                .shadow(color: shadowColor, radius: 10, x: 0, y: 4)

            // Brilho dourado ultrafino no topo da superfície esmaltada
            outerShape.fill(
                LinearGradient(
                    stops: [
                        .init(color: ArtDecoPaletteTokens.champagneGold.opacity(0.055), location: 0.0),
                        .init(color: ArtDecoPaletteTokens.ivory.opacity(0.015), location: 0.30),
                        .init(color: Color.clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            if let tintOverlay {
                outerShape.fill(
                    LinearGradient(
                        colors: [tintOverlay, tintOverlay.opacity(0.0)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }

            // Filete externo 1pt em ouro champanhe
            outerShape.strokeBorder(borderColor, lineWidth: borderLineWidth)

            // Filete interno recuado 3pt em baixa opacidade
            innerShape.strokeBorder(borderColor.opacity(0.32), lineWidth: 0.75)

            // Micro-losango dourado no topo central
            if showTopDiamond {
                ArtDecoTopDiamondOrnament(color: diamondColor)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Micro-losango dourado e filetes laterais mínimos centralizados no topo do card Art Déco.
struct ArtDecoTopDiamondOrnament: View {
    let color: Color

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            guard size.width > 64, size.height > 32 else { return }
            let midX = size.width * 0.5
            let y: CGFloat = 0.8

            // Pequeno losango centrado sobre o filete superior
            let halfW: CGFloat = 4.2
            let halfH: CGFloat = 3.0
            var diamond = Path()
            diamond.move(to: CGPoint(x: midX, y: y - halfH + 2.5))
            diamond.addLine(to: CGPoint(x: midX + halfW, y: y + 2.5))
            diamond.addLine(to: CGPoint(x: midX, y: y + halfH + 2.5))
            diamond.addLine(to: CGPoint(x: midX - halfW, y: y + 2.5))
            diamond.closeSubpath()

            context.fill(diamond, with: .color(ArtDecoPaletteTokens.surface))
            context.fill(diamond, with: .color(color.opacity(0.92)))

            // Pequenos flancos geométricos ao lado do losango
            var flanks = Path()
            flanks.move(to: CGPoint(x: midX - halfW - 9, y: y + 2.5))
            flanks.addLine(to: CGPoint(x: midX - halfW - 2.5, y: y + 2.5))
            flanks.move(to: CGPoint(x: midX + halfW + 2.5, y: y + 2.5))
            flanks.addLine(to: CGPoint(x: midX + halfW + 9, y: y + 2.5))
            context.stroke(flanks, with: .color(color.opacity(0.62)), lineWidth: 0.85)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Micro-badge luxuoso Art Déco 1920 com losango dourado e letras serifadas espaçadas.
struct ArtDecoGildedBadge: View {
    let text: String
    var accent: Color = ArtDecoPaletteTokens.champagneGold

    var body: some View {
        HStack(spacing: 5) {
            ArtDecoDiamondShape()
                .fill(accent)
                .frame(width: 5.5, height: 5.5)
            Text(text)
                .font(.system(size: 9.2, weight: .semibold, design: .serif))
                .tracking(1.3)
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            ArtDecoDiamondShape()
                .fill(accent)
                .frame(width: 5.5, height: 5.5)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .background {
            ArtDecoSteppedRectangle(step: 3.5)
                .fill(accent.opacity(0.10))
                .overlay(
                    ArtDecoSteppedRectangle(step: 3.5)
                        .strokeBorder(ArtDecoPaletteTokens.champagneGold.opacity(0.60), lineWidth: 0.9)
                )
        }
    }
}

// MARK: - 2. Home: Monitor de Saúde (2×3) → Indicadores de Latão (Estilo Elevador 1920)

/// Barra vertical refinada estilo indicador de elevador 1920:
/// moldura escalonada fina em ouro champanhe `#D4AF37`, marcações simétricas em degrau dos dois lados,
/// coluna esmaltada interna e ponteiro em formato de losango dourado.
struct ArtDecoBrassElevatorIndicatorView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPosition: Double?
    let tint: Color

    var body: some View {
        let totalWidth: CGFloat = 28
        let totalHeight: CGFloat = 78
        let barWidth: CGFloat = 12
        let barHeight: CGFloat = 72
        let clamped = normalizedPosition.map { min(max($0, 0.08), 0.92) }

        ZStack {
            HStack(spacing: 2.5) {
                // Marcações simétricas em degrau à esquerda
                steppedSideTicks(isLeft: true, height: barHeight - 10)

                // Coluna central emoldurada em ouro champanhe
                ZStack(alignment: .bottom) {
                    ArtDecoSteppedRectangle(step: 2.5)
                        .fill(Color(.sRGB, red: 0x0A / 255.0, green: 0x0B / 255.0, blue: 0x10 / 255.0, opacity: 1.0))
                        .frame(width: barWidth, height: barHeight)

                    // Zona central ótima sutil (faixa 25%–75%)
                    Rectangle()
                        .fill(ArtDecoPaletteTokens.champagneGold.opacity(0.11))
                        .frame(width: barWidth - 4, height: barHeight * 0.42)
                        .offset(y: -barHeight * 0.28)

                    // Preenchimento vertical esmaltado até a leitura atual
                    if let level = clamped {
                        let innerH = barHeight - 8
                        let fillH = max(8, innerH * level)
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: tint.opacity(0.95), location: 0.0),
                                        .init(color: tint.opacity(0.60), location: 0.55),
                                        .init(color: ArtDecoPaletteTokens.champagneGold.opacity(0.28), location: 1.0)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: barWidth - 5, height: fillH)
                            .padding(.bottom, 4)
                            .animation(
                                reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.84),
                                value: level
                            )
                    }

                    // Moldura externa em ouro champanhe + coroa superior e base de latão
                    ArtDecoSteppedRectangle(step: 2.5)
                        .strokeBorder(ArtDecoPaletteTokens.champagneGold.opacity(0.82), lineWidth: 1.1)
                        .frame(width: barWidth, height: barHeight)

                    // Ponteiro em formato de losango dourado na altura exata do valor
                    if let level = clamped {
                        let usableH = barHeight - 14
                        let offsetY = -(7 + usableH * level) + 5.5
                        ArtDecoDiamondShape()
                            .fill(
                                LinearGradient(
                                    colors: [ArtDecoPaletteTokens.goldHighlight, ArtDecoPaletteTokens.champagneGold],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 11, height: 11)
                            .overlay(
                                ArtDecoDiamondShape()
                                    .strokeBorder(ArtDecoPaletteTokens.obsidianInk, lineWidth: 1.25)
                            )
                            .offset(y: offsetY)
                            .animation(
                                reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.84),
                                value: level
                            )
                    }
                }
                .frame(width: barWidth, height: barHeight)

                // Marcações simétricas em degrau à direita
                steppedSideTicks(isLeft: false, height: barHeight - 10)
            }
        }
        .frame(width: totalWidth, height: totalHeight)
        .accessibilityHidden(true)
    }

    private func steppedSideTicks(isLeft: Bool, height: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { idx in
                let isCenter = (idx == 3)
                let isMajor = (idx == 0 || idx == 3 || idx == 6)
                let w: CGFloat = isCenter ? 5.5 : (isMajor ? 4.2 : 2.6)
                HStack(spacing: 0) {
                    if isLeft { Spacer(minLength: 0) }
                    Rectangle()
                        .fill(
                            isCenter
                                ? ArtDecoPaletteTokens.champagneGold.opacity(0.92)
                                : ArtDecoPaletteTokens.champagneGold.opacity(isMajor ? 0.62 : 0.34)
                        )
                        .frame(width: w, height: isCenter ? 1.3 : 0.9)
                    if !isLeft { Spacer(minLength: 0) }
                }
                if idx < 6 { Spacer(minLength: 0) }
            }
        }
        .frame(width: 6, height: height)
    }
}

// MARK: - 3. Barra de Progresso Geométrica Art Déco (Metas, Pilares de Biologia & Stress)

struct ArtDecoSteppedProgressBarView: View {
    @Environment(\.vitalTheme) private var theme
    let progress: Double
    let tint: Color
    var endTint: Color? = nil
    var height: CGFloat = 5.5
    var targetFraction: Double? = nil

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        let secondTint = endTint ?? ArtDecoPaletteTokens.champagneGold

        GeometryReader { geo in
            let w = geo.size.width
            let fillW = max(clamped > 0 ? height + 2 : 0, w * clamped)

            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(theme.ringTrack)
                    .frame(height: height)
                    .overlay(
                        Rectangle()
                            .strokeBorder(ArtDecoPaletteTokens.champagneGold.opacity(0.45), lineWidth: 0.75)
                    )

                if clamped > 0 {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [tint, secondTint],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: fillW, height: height)

                    ArtDecoDiamondShape()
                        .fill(ArtDecoPaletteTokens.goldHighlight)
                        .frame(width: height + 3.5, height: height + 3.5)
                        .overlay(
                            ArtDecoDiamondShape()
                                .strokeBorder(ArtDecoPaletteTokens.obsidianInk, lineWidth: 0.9)
                        )
                        .offset(x: min(max(0, fillW - (height + 3.5) * 0.5), max(0, w - (height + 3.5))))
                }

                if let targetFraction {
                    Rectangle()
                        .fill(ArtDecoPaletteTokens.champagneGold)
                        .frame(width: 1.5, height: height + 4)
                        .offset(x: w * min(max(targetFraction, 0), 1) - 0.75)
                }
            }
            .frame(height: max(height + 4, 10))
        }
        .frame(height: max(height + 4, 10))
    }
}

// MARK: - 4. Biology: Leque Solar Art Déco (*Sunburst Fan*)

/// Transforma o arco de Idade Biológica em um Leque Solar Art Déco (*Sunburst Fan*):
/// raios dourados muito sutis por dentro do traço, arco esmeralda/ouro de alto contraste,
/// pequeno losango dourado no topo externo de `0.0` e ponteiro em losango no delta atual.
struct ArtDecoSunburstBiologyArcView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let deltaYears: Double
    var metrics: BiologicalAgeGaugeMetrics = .hero

    var body: some View {
        let ringRadius = metrics.radius
        let lineWidth = metrics.lineWidth
        let startDegrees = metrics.startDegrees
        let sweepDegrees = metrics.sweepDegrees
        let indicatorAngle = metrics.indicatorAngle(for: deltaYears)

        ZStack {
            // Brilho radial dourado sutil por trás do leque solar
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: ArtDecoPaletteTokens.champagneGold.opacity(0.18), location: 0.0),
                            .init(color: ArtDecoPaletteTokens.emeraldDeep.opacity(0.10), location: 0.50),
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
                let innerEdge = ringRadius - lineWidth / 2
                let outerEdge = ringRadius + lineWidth / 2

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

                // 1. Leque Solar Art Déco: 36 raios dourados em baixa opacidade, longe do texto central
                let rayCount = 36
                for idx in 0...rayCount {
                    let rad = (startDegrees + Double(idx) / Double(rayCount) * sweepDegrees) * .pi / 180.0
                    let isMajor = (idx % 3 == 0)
                    let isMedium = (idx % 2 == 0)
                    let rStart: CGFloat = ringRadius * (isMajor ? 0.68 : (isMedium ? 0.74 : 0.80))
                    let rEnd: CGFloat = innerEdge - 7

                    var ray = Path()
                    ray.move(to: CGPoint(x: center.x + cos(rad) * rStart, y: center.y + sin(rad) * rStart))
                    ray.addLine(to: CGPoint(x: center.x + cos(rad) * rEnd, y: center.y + sin(rad) * rEnd))

                    let opacity: Double = isMajor ? 0.24 : (isMedium ? 0.13 : 0.08)
                    context.stroke(
                        ray,
                        with: .color(ArtDecoPaletteTokens.champagneGold.opacity(opacity)),
                        style: StrokeStyle(lineWidth: isMajor ? 1.1 : 0.7, lineCap: .butt)
                    )
                }

                // 2. Filetes concêntricos escalonados em ouro champanhe (colados por dentro e por fora do traço)
                for (r, op, lw) in [
                    (innerEdge - 3.0, 0.52, 1.0 as CGFloat),
                    (innerEdge - 7.0, 0.22, 0.7),
                    (outerEdge + 3.0, 0.42, 0.9)
                ] {
                    context.stroke(ringPath(r), with: .color(ArtDecoPaletteTokens.champagneGold.opacity(op)), lineWidth: lw)
                }

                // 3. Trilho escuro obsidiana + 4. arco esmeralda/ouro de alto contraste
                let bgArc = ringPath(ringRadius)
                context.stroke(bgArc, with: .color(theme.arcTrack), style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                context.stroke(
                    bgArc,
                    with: .color(ArtDecoPaletteTokens.emeraldBright.opacity(0.20)),
                    style: StrokeStyle(lineWidth: lineWidth + 4, lineCap: .butt)
                )
                context.stroke(
                    bgArc,
                    with: .conicGradient(
                        Gradient(stops: [
                            .init(color: ArtDecoPaletteTokens.sapphireBright, location: 0.0),
                            .init(color: ArtDecoPaletteTokens.emeraldBright, location: 0.30),
                            .init(color: ArtDecoPaletteTokens.champagneGold, location: 0.54),
                            .init(color: ArtDecoPaletteTokens.amberGold, location: 0.68),
                            .init(color: ArtDecoPaletteTokens.crimson, location: 0.78),
                            .init(color: ArtDecoPaletteTokens.sapphireBright, location: 1.0)
                        ]),
                        center: center,
                        angle: .degrees(startDegrees)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth - 1, lineCap: .butt)
                )

                // 5. Pequeno losango dourado encostado no topo externo de 0.0
                let crownCenter = CGPoint(x: center.x, y: center.y - (outerEdge + 6.5))
                let cd: CGFloat = 5.2
                var crown = Path()
                crown.move(to: CGPoint(x: crownCenter.x, y: crownCenter.y - cd))
                crown.addLine(to: CGPoint(x: crownCenter.x + cd * 0.85, y: crownCenter.y))
                crown.addLine(to: CGPoint(x: crownCenter.x, y: crownCenter.y + cd))
                crown.addLine(to: CGPoint(x: crownCenter.x - cd * 0.85, y: crownCenter.y))
                crown.closeSubpath()
                context.fill(crown, with: .color(ArtDecoPaletteTokens.goldHighlight))
                context.stroke(crown, with: .color(ArtDecoPaletteTokens.champagneGold), lineWidth: 1.0)
            }

            // 6. Ponteiro em losango dourado na posição exata do delta
            ZStack {
                ArtDecoDiamondShape()
                    .fill(ArtDecoPaletteTokens.champagneGold.opacity(0.32))
                    .frame(width: 24, height: 24)
                ArtDecoDiamondShape()
                    .fill(
                        LinearGradient(
                            colors: [ArtDecoPaletteTokens.goldHighlight, ArtDecoPaletteTokens.champagneGold],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 15, height: 15)
                    .overlay(
                        ArtDecoDiamondShape()
                            .strokeBorder(ArtDecoPaletteTokens.obsidianInk, lineWidth: 1.6)
                    )
            }
            .offset(y: -ringRadius)
            .rotationEffect(.degrees(indicatorAngle))
            .animation(
                reduceMotion ? nil : .spring(response: 0.50, dampingFraction: 0.82),
                value: indicatorAngle
            )
        }
    }
}

// MARK: - 5. Biology: Barra de Ritmo de Envelhecimento com Ponteiro em Losango Dourado

struct ArtDecoDiamondPaceBarView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPace: Double
    let paceColor: Color

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let diamondSize: CGFloat = 16
            let usable = max(1, w - diamondSize)
            let offsetX = usable * min(max(normalizedPace, 0.0), 1.0)

            ZStack(alignment: .leading) {
                // Canaleta escalonada com filete em ouro champanhe
                Rectangle()
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: ArtDecoPaletteTokens.sapphireBright, location: 0.0),
                                .init(color: ArtDecoPaletteTokens.emeraldBright, location: 0.38),
                                .init(color: ArtDecoPaletteTokens.champagneGold, location: 0.68),
                                .init(color: ArtDecoPaletteTokens.crimson, location: 1.0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 7)
                    .overlay(
                        Rectangle()
                            .strokeBorder(ArtDecoPaletteTokens.champagneGold.opacity(0.80), lineWidth: 1.0)
                    )

                // Marcador central 1.0x em marfim/ouro
                Rectangle()
                    .fill(ArtDecoPaletteTokens.ivory)
                    .frame(width: 1.8, height: 13)
                    .offset(x: (w / 2.0) - 0.9)

                // Ponteiro em losango dourado
                ArtDecoDiamondShape()
                    .fill(
                        LinearGradient(
                            colors: [ArtDecoPaletteTokens.goldHighlight, ArtDecoPaletteTokens.champagneGold],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: diamondSize, height: diamondSize)
                    .overlay(
                        ArtDecoDiamondShape()
                            .strokeBorder(ArtDecoPaletteTokens.obsidianInk, lineWidth: 1.6)
                    )
                    .overlay(
                        ArtDecoDiamondShape()
                            .fill(paceColor)
                            .frame(width: 5.5, height: 5.5)
                    )
                    .offset(x: offsetX)
                    .animation(
                        reduceMotion ? nil : .spring(response: 0.44, dampingFraction: 0.84),
                        value: normalizedPace
                    )
            }
            .frame(height: diamondSize)
        }
        .frame(height: 16)
    }
}
