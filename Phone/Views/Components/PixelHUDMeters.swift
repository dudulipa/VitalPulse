import SwiftUI

// MARK: - 1. Anel Segmentado em Blocos HP (Home 3 Anéis + Mini-Anéis de Metas Diárias)

/// Medidor circular arcade/RPG composto por blocos retangulares discretos ao redor do anel.
/// Usado exclusivamente quando `theme.isEightBit == true`.
struct PixelSegmentedRingView: View {
    let progress: Double?
    let activeColor: Color
    var emptyColor: Color = Color(.sRGB, red: 0x25 / 255.0, green: 0x2D / 255.0, blue: 0x44 / 255.0, opacity: 1.0)
    var outlineColor: Color = Color(.sRGB, red: 0x08 / 255.0, green: 0x0A / 255.0, blue: 0x10 / 255.0, opacity: 1.0)
    var segmentCount: Int = 16
    var thickness: CGFloat = 9
    var gapDegrees: Double = 5.5
    var outlineWidth: CGFloat = 1.0

    private var filledCount: Int {
        guard let progress else { return 0 }
        let clamped = min(max(progress, 0.0), 1.0)
        guard clamped > 0 else { return 0 }
        return max(1, min(segmentCount, Int((clamped * Double(segmentCount)).rounded())))
    }

    var body: some View {
        let count = max(4, segmentCount)
        let lit = filledCount

        Canvas(rendersAsynchronously: false) { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outerR = side / 2 - outlineWidth
            let innerR = max(2, outerR - thickness)
            let stepDeg = 360.0 / Double(count)
            let arcSpan = max(2.0, stepDeg - gapDegrees)

            for idx in 0..<count {
                let startDeg = -90.0 + Double(idx) * stepDeg + gapDegrees / 2.0
                let endDeg = startDeg + arcSpan

                let path = Self.segmentBlockPath(
                    center: center,
                    innerRadius: innerR,
                    outerRadius: outerR,
                    startDegrees: startDeg,
                    endDegrees: endDeg
                )

                let fillColor = idx < lit ? activeColor : emptyColor
                context.fill(path, with: .color(fillColor))
                context.stroke(
                    path,
                    with: .color(outlineColor),
                    style: StrokeStyle(lineWidth: outlineWidth, lineJoin: .miter)
                )
            }
        }
        .accessibilityHidden(true)
    }

    /// Constrói um bloco reto trapezoidal/retangular ao longo do anel (arestas secas estilo pixel art).
    fileprivate static func segmentBlockPath(
        center: CGPoint,
        innerRadius: CGFloat,
        outerRadius: CGFloat,
        startDegrees: Double,
        endDegrees: Double
    ) -> Path {
        let a1 = startDegrees * .pi / 180.0
        let a2 = endDegrees * .pi / 180.0
        let p1 = CGPoint(x: center.x + cos(a1) * innerRadius, y: center.y + sin(a1) * innerRadius)
        let p2 = CGPoint(x: center.x + cos(a1) * outerRadius, y: center.y + sin(a1) * outerRadius)
        let p3 = CGPoint(x: center.x + cos(a2) * outerRadius, y: center.y + sin(a2) * outerRadius)
        let p4 = CGPoint(x: center.x + cos(a2) * innerRadius, y: center.y + sin(a2) * innerRadius)

        var path = Path()
        path.move(to: p1)
        path.addLine(to: p2)
        path.addLine(to: p3)
        path.addLine(to: p4)
        path.closeSubpath()
        return path
    }
}

// MARK: - 2. Arco 270° em Blocos HP para a Idade Biológica (`BiologyView`)

/// Arco de `270°` em blocos discretos com marcador reto `0.0` no topo e indicador quadrado pixelado
/// cravado matematicamente na linha média do trilho.
struct PixelSegmentedBiologyArcView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let deltaYears: Double
    let formattedDelta: String
    let subtitleUppercase: String
    var arcDiameter: CGFloat = 212
    var strokeWidth: CGFloat = 24

    private let startDegrees: Double = 135
    private let sweepDegrees: Double = 270
    private let segmentCount: Int = 24

    /// Ângulo em graus a partir do topo (`0°` = 12h, `-135°` = `-10 anos`, `+135°` = `+10 anos`).
    private var indicatorAngleFromTop: Double {
        let clamped = min(max(deltaYears, -10.0), 10.0)
        return (clamped / 10.0) * (sweepDegrees / 2.0)
    }

    /// Índice do segmento onde o indicador está posicionado (0...segmentCount-1).
    private var activeSegmentIndex: Int {
        let normalized = (min(max(deltaYears, -10.0), 10.0) + 10.0) / 20.0
        return min(segmentCount - 1, max(0, Int((normalized * Double(segmentCount)).rounded(.down))))
    }

    var body: some View {
        let accent = theme.biologyAccentColor(for: deltaYears)
        let midRadius = (arcDiameter - strokeWidth) / 2.0
        let emptyColor = theme.surfaceElevated
        let outlineColor = theme.pixelOuterBorder
        let halfIndex = segmentCount / 2
        let currentIdx = activeSegmentIndex

        ZStack {
            // 1. 24 segmentos discretos ao longo dos 270°
            Canvas(rendersAsynchronously: false) { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let outerR = min(size.width, size.height) / 2 - 1
                let innerR = max(4, outerR - strokeWidth)
                let stepDeg = sweepDegrees / Double(segmentCount)
                let gapDeg = 2.6
                let arcSpan = max(2.0, stepDeg - gapDeg)

                for idx in 0..<segmentCount {
                    let sDeg = startDegrees + Double(idx) * stepDeg + gapDeg / 2.0
                    let eDeg = sDeg + arcSpan
                    let path = PixelSegmentedRingView.segmentBlockPath(
                        center: center,
                        innerRadius: innerR,
                        outerRadius: outerR,
                        startDegrees: sDeg,
                        endDegrees: eDeg
                    )

                    // Segmentos entre o centro (0.0) e o valor atual ficam acesos; os demais mostram trilha RPG sutil
                    let isHighlighted: Bool
                    if deltaYears < -0.15 {
                        isHighlighted = idx >= currentIdx && idx < halfIndex
                    } else if deltaYears > 0.15 {
                        isHighlighted = idx >= halfIndex && idx <= currentIdx
                    } else {
                        isHighlighted = idx == halfIndex - 1 || idx == halfIndex
                    }

                    let fill: Color = isHighlighted ? accent : emptyColor
                    context.fill(path, with: .color(fill))
                    context.stroke(
                        path,
                        with: .color(outlineColor),
                        style: StrokeStyle(lineWidth: 1.25, lineJoin: .miter)
                    )
                }
            }

            // 2. Marcador superior reto de 0.0 (contido 100% dentro da espessura do trilho)
            Rectangle()
                .fill(theme.textPrimary)
                .frame(width: 3, height: strokeWidth - 6)
                .overlay(
                    Rectangle()
                        .strokeBorder(outlineColor, lineWidth: 1)
                )
                .offset(y: -midRadius)

            // 3. Indicador quadrado pixelado cravado exatamente na linha média do arco
            Rectangle()
                .fill(accent)
                .frame(width: 16, height: 16)
                .overlay(
                    Rectangle()
                        .inset(by: 1.5)
                        .strokeBorder(theme.textPrimary, lineWidth: 2)
                )
                .overlay(
                    Rectangle()
                        .strokeBorder(outlineColor, lineWidth: 1.5)
                )
                .offset(y: -midRadius)
                .rotationEffect(.degrees(indicatorAngleFromTop))
                .animation(
                    theme.standardAnimation(reduceMotion: reduceMotion),
                    value: indicatorAngleFromTop
                )

            // 4. Número central em Silkscreen-Regular + subtítulo uppercase
            VStack(spacing: 4) {
                Text(formattedDelta)
                    .vitalFont(.heroGiantNumber)
                    .foregroundStyle(accent)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(.numericText())

                Text(subtitleUppercase)
                    .vitalFont(.badge)
                    .tracking(0.4)
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .offset(y: 6)
        }
        .frame(width: arcDiameter, height: arcDiameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Diferença da Idade Biológica: \(formattedDelta) \(subtitleUppercase)")
    }
}

// MARK: - 3. Barra de Ritmo de Envelhecimento (Pace of Aging) em Blocos HP

/// Barra horizontal de status RPG com 20 blocos discretos coloridos por zona e cursor quadrado pixelado.
struct PixelPaceOfAgingBarView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPace: Double
    let paceColor: Color
    var segmentCount: Int = 20

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let cursorSize: CGFloat = 14
            let usableWidth = max(1, width - cursorSize)
            let cursorOffset = usableWidth * min(max(normalizedPace, 0), 1)
            let activeIdx = min(segmentCount - 1, max(0, Int((normalizedPace * Double(segmentCount)).rounded(.down))))

            ZStack(alignment: .leading) {
                HStack(spacing: 2) {
                    ForEach(0..<segmentCount, id: \.self) { idx in
                        let segColor = segmentZoneColor(for: idx)
                        Rectangle()
                            .fill(idx <= activeIdx ? segColor : segColor.opacity(0.24))
                            .frame(maxWidth: .infinity)
                            .frame(height: 10)
                            .overlay(
                                Rectangle()
                                    .strokeBorder(theme.pixelOuterBorder, lineWidth: 1)
                            )
                    }
                }

                // Marcador central reto de 1.0x (Equilibrado)
                Rectangle()
                    .fill(theme.textPrimary)
                    .frame(width: 2, height: 14)
                    .offset(x: (width / 2.0) - 1.0)

                // Cursor quadrado pixelado
                Rectangle()
                    .fill(paceColor)
                    .frame(width: cursorSize, height: cursorSize)
                    .overlay(
                        Rectangle()
                            .inset(by: 1.5)
                            .strokeBorder(theme.textPrimary, lineWidth: 2)
                    )
                    .overlay(
                        Rectangle()
                            .strokeBorder(theme.pixelOuterBorder, lineWidth: 1.5)
                    )
                    .offset(x: cursorOffset)
                    .animation(
                        theme.standardAnimation(reduceMotion: reduceMotion),
                        value: normalizedPace
                    )
            }
            .frame(height: cursorSize)
        }
        .frame(height: 14)
    }

    private func segmentZoneColor(for index: Int) -> Color {
        let ratio = Double(index) / Double(max(1, segmentCount - 1))
        if ratio < 0.35 {
            return theme.biologyYoungStart
        } else if ratio < 0.62 {
            return theme.biologyAlignedStart
        } else if ratio < 0.82 {
            return theme.biologyOlderStart
        } else {
            return theme.biologyOlderEnd
        }
    }
}

// MARK: - 4. Mini-Barra Horizontal de Progresso em Blocos HP

struct PixelLinearHPBarView: View {
    @Environment(\.vitalTheme) private var theme

    let progress: Double
    let tint: Color
    var segmentCount: Int = 14
    var height: CGFloat = 7
    var targetFraction: Double? = nil

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)
        let lit = clamped > 0 ? max(1, min(segmentCount, Int((clamped * Double(segmentCount)).rounded()))) : 0

        GeometryReader { geo in
            ZStack(alignment: .leading) {
                HStack(spacing: 2) {
                    ForEach(0..<segmentCount, id: \.self) { idx in
                        Rectangle()
                            .fill(idx < lit ? tint : theme.surfaceElevated)
                            .frame(maxWidth: .infinity)
                            .frame(height: height)
                            .overlay(
                                Rectangle()
                                    .strokeBorder(theme.pixelOuterBorder, lineWidth: 1)
                            )
                    }
                }

                if let targetFraction {
                    Rectangle()
                        .fill(theme.textPrimary)
                        .frame(width: 2, height: height + 4)
                        .offset(x: geo.size.width * min(max(targetFraction, 0), 1) - 1)
                }
            }
            .frame(height: targetFraction != nil ? height + 4 : height)
        }
        .frame(height: targetFraction != nil ? height + 4 : height)
    }
}

// MARK: - 5. Barra Vertical Segmentada de Faixa Pessoal (Monitor de Saúde 2×3)

/// Mini-barra vertical em 10 blocos estilo RPG com faixa pessoal central destacada e marcador quadrado.
struct PixelVerticalRangeBarView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPosition: Double?
    let tint: Color

    private let segmentCount: Int = 10

    var body: some View {
        let width: CGFloat = 18
        let height: CGFloat = 76
        let markerSize: CGFloat = 11

        ZStack {
            VStack(spacing: 2) {
                ForEach(0..<segmentCount, id: \.self) { idx in
                    // Índices 3...6 correspondem à faixa central [25%...75%] do baseline pessoal de 60 dias
                    let isBaselineBand = (idx >= 3 && idx <= 6)
                    Rectangle()
                        .fill(isBaselineBand ? tint.opacity(0.36) : theme.rangeIndicatorTrack)
                        .overlay(
                            Rectangle()
                                .strokeBorder(
                                    isBaselineBand ? tint.opacity(0.85) : theme.pixelInnerHighlight.opacity(0.55),
                                    lineWidth: 1
                                )
                        )
                }
            }
            .frame(width: 12, height: height)

            if let position = normalizedPosition {
                let clamped = min(max(position, 0.08), 0.92)
                let usable = height - 8 - markerSize
                let yPos = 4 + (markerSize / 2) + ((1.0 - clamped) * usable)

                Rectangle()
                    .fill(theme.rangeIndicatorDotCenter)
                    .frame(width: markerSize, height: markerSize)
                    .overlay(
                        Rectangle()
                            .inset(by: 1)
                            .strokeBorder(tint, lineWidth: 2)
                    )
                    .overlay(
                        Rectangle()
                            .strokeBorder(theme.pixelOuterBorder, lineWidth: 1)
                    )
                    .position(x: width / 2, y: yPos)
                    .animation(
                        theme.standardAnimation(reduceMotion: reduceMotion),
                        value: clamped
                    )
            }
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}
