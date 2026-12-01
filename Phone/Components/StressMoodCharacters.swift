import SwiftUI

/// Ícone vetorial 100% em código (Canvas/Path) dos 4 "bonequinhos" de nível de estresse.
/// Nitidez infinita em Light e Dark mode, zero risco de assets quebrados no XcodeGen.
struct StressMoodCharacterView: View {
    let mood: StressMoodLevel
    var size: CGFloat = VitalTheme.Layout.moodCharacterSize
    var isActive: Bool = true

    private var baseColor: Color {
        VitalTheme.Palette.moodColor(for: mood)
    }

    var body: some View {
        Canvas { context, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let s = min(w, h)
            let rect = CGRect(x: (w - s) / 2, y: (h - s) / 2, width: s, height: s)

            // 1. Círculo base
            let circlePath = Path(ellipseIn: rect)
            context.fill(circlePath, with: .color(baseColor))

            // 2. Detalhe sutil de coração na bochecha inferior direita
            let heartSize = s * 0.25
            let heartRect = CGRect(
                x: rect.minX + s * 0.69,
                y: rect.minY + s * 0.48,
                width: heartSize,
                height: heartSize
            )
            let heartPath = Self.heartPath(in: heartRect)
            context.fill(heartPath, with: .color(VitalTheme.Palette.moodHeartHighlight))

            // 3. Expressão facial específica do estado
            let ink = VitalTheme.Palette.moodFeatureInk
            switch mood {
            case .great:
                drawGreatFace(in: &context, rect: rect, ink: ink)
            case .normal:
                drawNormalFace(in: &context, rect: rect, ink: ink)
            case .payAttention:
                drawPayAttentionFace(in: &context, rect: rect, ink: ink)
            case .overload:
                drawOverloadFace(in: &context, rect: rect, ink: ink)
            }
        }
        .frame(width: size, height: size)
        .opacity(isActive ? 1.0 : 0.45)
        .scaleEffect(isActive ? 1.0 : 0.90)
        .shadow(
            color: isActive ? baseColor.opacity(0.45) : Color.clear,
            radius: isActive ? 8 : 0,
            x: 0,
            y: isActive ? 3 : 0
        )
        .accessibilityHidden(true)
    }

    // MARK: - Expressões Vetoriais

    private func drawGreatFace(in context: inout GraphicsContext, rect: CGRect, ink: Color) {
        let s = rect.width
        // Lentes dos óculos escuros (arredondadas estilo cool)
        let leftLens = Path(
            roundedRect: CGRect(x: rect.minX + s * 0.16, y: rect.minY + s * 0.24, width: s * 0.30, height: s * 0.22),
            cornerRadius: s * 0.09
        )
        let rightLens = Path(
            roundedRect: CGRect(x: rect.minX + s * 0.51, y: rect.minY + s * 0.21, width: s * 0.30, height: s * 0.22),
            cornerRadius: s * 0.09
        )
        var bridge = Path()
        bridge.move(to: CGPoint(x: rect.minX + s * 0.44, y: rect.minY + s * 0.30))
        bridge.addLine(to: CGPoint(x: rect.minX + s * 0.54, y: rect.minY + s * 0.28))

        context.fill(leftLens, with: .color(ink))
        context.fill(rightLens, with: .color(ink))
        context.stroke(bridge, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.055, lineCap: .round))

        // Brilho estrelinha na lente esquerda
        let starCenter = CGPoint(x: rect.minX + s * 0.18, y: rect.minY + s * 0.31)
        let starPath = Self.sparklePath(center: starCenter, radius: s * 0.065)
        context.fill(starPath, with: .color(VitalTheme.Palette.moodGlassesGlint))

        // Sorriso confiante
        var smile = Path()
        smile.move(to: CGPoint(x: rect.minX + s * 0.42, y: rect.minY + s * 0.56))
        smile.addQuadCurve(
            to: CGPoint(x: rect.minX + s * 0.58, y: rect.minY + s * 0.52),
            control: CGPoint(x: rect.minX + s * 0.51, y: rect.minY + s * 0.60)
        )
        context.stroke(smile, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.06, lineCap: .round))
    }

    private func drawNormalFace(in context: inout GraphicsContext, rect: CGRect, ink: Color) {
        let s = rect.width
        // Sobrancelhas serenas
        var leftBrow = Path()
        leftBrow.move(to: CGPoint(x: rect.minX + s * 0.28, y: rect.minY + s * 0.28))
        leftBrow.addLine(to: CGPoint(x: rect.minX + s * 0.41, y: rect.minY + s * 0.28))
        var rightBrow = Path()
        rightBrow.move(to: CGPoint(x: rect.minX + s * 0.57, y: rect.minY + s * 0.28))
        rightBrow.addLine(to: CGPoint(x: rect.minX + s * 0.70, y: rect.minY + s * 0.31))
        context.stroke(leftBrow, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.045, lineCap: .round))
        context.stroke(rightBrow, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.045, lineCap: .round))

        // Olhos ovais
        let leftEye = Path(ellipseIn: CGRect(x: rect.minX + s * 0.31, y: rect.minY + s * 0.39, width: s * 0.075, height: s * 0.115))
        let rightEye = Path(ellipseIn: CGRect(x: rect.minX + s * 0.59, y: rect.minY + s * 0.41, width: s * 0.075, height: s * 0.115))
        context.fill(leftEye, with: .color(ink))
        context.fill(rightEye, with: .color(ink))

        // Sorriso calmo
        var smile = Path()
        smile.move(to: CGPoint(x: rect.minX + s * 0.44, y: rect.minY + s * 0.59))
        smile.addQuadCurve(
            to: CGPoint(x: rect.minX + s * 0.55, y: rect.minY + s * 0.55),
            control: CGPoint(x: rect.minX + s * 0.52, y: rect.minY + s * 0.62)
        )
        context.stroke(smile, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.055, lineCap: .round))
    }

    private func drawPayAttentionFace(in context: inout GraphicsContext, rect: CGRect, ink: Color) {
        let s = rect.width
        // Olhos fechados tranquilos / alerta leve (arcos suaves em U)
        var leftEye = Path()
        leftEye.move(to: CGPoint(x: rect.minX + s * 0.27, y: rect.minY + s * 0.30))
        leftEye.addQuadCurve(
            to: CGPoint(x: rect.minX + s * 0.40, y: rect.minY + s * 0.30),
            control: CGPoint(x: rect.minX + s * 0.335, y: rect.minY + s * 0.35)
        )
        var rightEye = Path()
        rightEye.move(to: CGPoint(x: rect.minX + s * 0.58, y: rect.minY + s * 0.30))
        rightEye.addQuadCurve(
            to: CGPoint(x: rect.minX + s * 0.71, y: rect.minY + s * 0.30),
            control: CGPoint(x: rect.minX + s * 0.645, y: rect.minY + s * 0.35)
        )
        context.stroke(leftEye, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.055, lineCap: .round))
        context.stroke(rightEye, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.055, lineCap: .round))

        // Boca serena reta/levemente curvada
        var mouth = Path()
        mouth.move(to: CGPoint(x: rect.minX + s * 0.38, y: rect.minY + s * 0.43))
        mouth.addQuadCurve(
            to: CGPoint(x: rect.minX + s * 0.60, y: rect.minY + s * 0.43),
            control: CGPoint(x: rect.minX + s * 0.49, y: rect.minY + s * 0.47)
        )
        context.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.06, lineCap: .round))
    }

    private func drawOverloadFace(in context: inout GraphicsContext, rect: CGRect, ink: Color) {
        let s = rect.width
        // Sobrancelhas inclinadas cansadas
        var leftBrow = Path()
        leftBrow.move(to: CGPoint(x: rect.minX + s * 0.24, y: rect.minY + s * 0.36))
        leftBrow.addLine(to: CGPoint(x: rect.minX + s * 0.37, y: rect.minY + s * 0.30))
        var rightBrow = Path()
        rightBrow.move(to: CGPoint(x: rect.minX + s * 0.56, y: rect.minY + s * 0.30))
        rightBrow.addLine(to: CGPoint(x: rect.minX + s * 0.70, y: rect.minY + s * 0.36))
        context.stroke(leftBrow, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.045, lineCap: .round))
        context.stroke(rightBrow, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.045, lineCap: .round))

        // Olhos semicerrados / sobrecarregados
        var leftEye = Path()
        leftEye.move(to: CGPoint(x: rect.minX + s * 0.25, y: rect.minY + s * 0.44))
        leftEye.addLine(to: CGPoint(x: rect.minX + s * 0.39, y: rect.minY + s * 0.42))
        var rightEye = Path()
        rightEye.move(to: CGPoint(x: rect.minX + s * 0.54, y: rect.minY + s * 0.42))
        rightEye.addLine(to: CGPoint(x: rect.minX + s * 0.69, y: rect.minY + s * 0.44))
        context.stroke(leftEye, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.055, lineCap: .round))
        context.stroke(rightEye, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.055, lineCap: .round))

        // Boca curvada para baixo (fadiga/sobrecarga)
        var frown = Path()
        frown.move(to: CGPoint(x: rect.minX + s * 0.38, y: rect.minY + s * 0.59))
        frown.addQuadCurve(
            to: CGPoint(x: rect.minX + s * 0.55, y: rect.minY + s * 0.59),
            control: CGPoint(x: rect.minX + s * 0.465, y: rect.minY + s * 0.51)
        )
        context.stroke(frown, with: .color(ink), style: StrokeStyle(lineWidth: s * 0.055, lineCap: .round))
    }

    private static func heartPath(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: rect.minX + w * 0.5, y: rect.maxY))
        path.addCurve(
            to: CGPoint(x: rect.minX, y: rect.minY + h * 0.35),
            control1: CGPoint(x: rect.minX + w * 0.15, y: rect.minY + h * 0.78),
            control2: CGPoint(x: rect.minX, y: rect.minY + h * 0.58)
        )
        path.addArc(
            center: CGPoint(x: rect.minX + w * 0.25, y: rect.minY + h * 0.30),
            radius: w * 0.25,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addArc(
            center: CGPoint(x: rect.minX + w * 0.75, y: rect.minY + h * 0.30),
            radius: w * 0.25,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addCurve(
            to: CGPoint(x: rect.minX + w * 0.5, y: rect.maxY),
            control1: CGPoint(x: rect.maxX, y: rect.minY + h * 0.58),
            control2: CGPoint(x: rect.minX + w * 0.85, y: rect.minY + h * 0.78)
        )
        path.closeSubpath()
        return path
    }

    private static func sparklePath(center: CGPoint, radius: CGFloat) -> Path {
        var path = Path()
        let inner = radius * 0.30
        path.move(to: CGPoint(x: center.x, y: center.y - radius))
        path.addQuadCurve(to: CGPoint(x: center.x + radius, y: center.y), control: CGPoint(x: center.x + inner, y: center.y - inner))
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y + radius), control: CGPoint(x: center.x + inner, y: center.y + inner))
        path.addQuadCurve(to: CGPoint(x: center.x - radius, y: center.y), control: CGPoint(x: center.x - inner, y: center.y + inner))
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y - radius), control: CGPoint(x: center.x - inner, y: center.y - inner))
        path.closeSubpath()
        return path
    }
}

/// Card principal de Status da Última Medição com os 4 personagens comparativos.
struct StressMoodPreviewCard: View {
    let latestScore: Int?
    let latestDate: Date?
    let activeMood: StressMoodLevel?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                    Text("Última Medição")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    measurementBadge
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Última Medição")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    measurementBadge
                }
            }

            HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                ForEach(StressMoodLevel.allCases) { mood in
                    let isSelected = (activeMood == mood)
                    VStack(spacing: Theme.Spacing.xs) {
                        StressMoodCharacterView(
                            mood: mood,
                            size: VitalTheme.Layout.moodCharacterSize,
                            isActive: activeMood == nil ? true : isSelected
                        )
                        .padding(Theme.Spacing.xxs)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isSelected ? VitalTheme.Palette.moodColor(for: mood) : Color.clear,
                                    lineWidth: Theme.Sizes.mapPinBorderWidth
                                )
                        )

                        Text(mood.title)
                            .font(isSelected ? Theme.Typography.captionBold : Theme.Typography.caption)
                            .foregroundStyle(
                                isSelected
                                    ? VitalTheme.Palette.moodColor(for: mood)
                                    : Theme.Colors.textSecondary
                            )
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, Theme.Spacing.xxs)

            if let mood = activeMood {
                Text(mood.shortCaption)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
        }
        .vitalInnerCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Status da última medição de estresse")
        .accessibilityValue(
            activeMood.map { mood in
                let scoreText = latestScore.map { "\($0) de 100" } ?? ""
                return "\(mood.title), \(scoreText)"
            } ?? "Sem medição recente"
        )
    }

    @ViewBuilder
    private var measurementBadge: some View {
        if let score = latestScore, let mood = activeMood {
            let color = VitalTheme.Palette.moodColor(for: mood)
            let timeStr = latestDate.map { $0.formatted(Date.FormatStyle(date: .omitted, time: .shortened)) } ?? ""
            Text(timeStr.isEmpty ? "\(score) • \(mood.title)" : "\(score) • \(timeStr)")
                .font(Theme.Typography.captionBold)
                .foregroundStyle(color)
                .monospacedDigit()
                .padding(.horizontal, Theme.Spacing.xs)
                .padding(.vertical, Theme.Spacing.xxs)
                .background(color.opacity(0.15))
                .clipShape(Capsule())
        } else {
            Text("Sem leitura")
                .font(Theme.Typography.captionBold)
                .foregroundStyle(Theme.Colors.textSecondary)
                .padding(.horizontal, Theme.Spacing.xs)
                .padding(.vertical, Theme.Spacing.xxs)
                .background(Theme.Colors.surfaceElevated)
                .clipShape(Capsule())
        }
    }
}
