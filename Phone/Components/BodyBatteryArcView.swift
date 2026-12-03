import SwiftUI

private struct OpenBatteryArcShape: Shape {
    let startAngleDegrees: Double
    let endAngleDegrees: Double

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2.0
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(startAngleDegrees),
            endAngle: .degrees(endAngleDegrees),
            clockwise: false
        )
        return path
    }
}

private struct ArcSlidingThumbView: View, Animatable {
    var progress: Double
    let startAngleDegrees: Double
    let sweepDegrees: Double
    let arcRadius: CGFloat
    let dotDiameter: CGFloat
    let haloDiameter: CGFloat
    let tint: Color
    let ringColor: Color

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width / 2.0, y: geo.size.height / 2.0)
            let clamped = min(max(progress, 0.0), 1.0)
            let angleDeg = startAngleDegrees + sweepDegrees * clamped
            let angleRad = angleDeg * .pi / 180.0
            let x = center.x + arcRadius * cos(angleRad)
            let y = center.y + arcRadius * sin(angleRad)

            ZStack {
                Circle()
                    .fill(tint.opacity(Theme.Sizes.arcThumbHaloOpacity))
                    .frame(width: haloDiameter, height: haloDiameter)

                Circle()
                    .fill(tint)
                    .frame(width: dotDiameter, height: dotDiameter)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                ringColor,
                                lineWidth: Theme.Sizes.arcThumbRingWidth
                            )
                    )
                    .shadow(
                        color: tint.opacity(Theme.Sizes.arcThumbShadowOpacity),
                        radius: Theme.Sizes.arcThumbShadowRadius,
                        x: 0,
                        y: 0
                    )
            }
            .position(x: x, y: y)
        }
    }
}

struct BodyBatteryArcView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.vitalTheme) private var theme

    let value: Int?
    let progress: Double
    let displayText: String
    var isCompact: Bool = false
    let onTapScore: () -> Void
    let onTapReadiness: () -> Void

    private static let startAngleDegrees: Double = 270.0 - (VitalTheme.Layout.arcSweepDegrees / 2.0) // 152.5°
    private static let endAngleDegrees: Double = 270.0 + (VitalTheme.Layout.arcSweepDegrees / 2.0)   // 387.5°

    private var clampedProgress: Double {
        min(max(progress, 0.0), 1.0)
    }

    private var dynamicColor: Color {
        theme.readinessColor(for: value)
    }

    private var readinessStatus: ReadinessStatus {
        ReadinessEngine.status(for: value)
    }

    private var arcSpringAnimation: Animation? {
        reduceMotion
            ? nil
            : .spring(
                response: Theme.Sizes.ringSpringResponse,
                dampingFraction: Theme.Sizes.ringSpringDamping
            )
    }

    var body: some View {
        if isCompact {
            compactArc
        } else {
            heroArc
        }
    }

    private var heroArc: some View {
        let width = VitalTheme.Layout.arcWidth
        let lineWidth = VitalTheme.Layout.arcLineWidth
        let circleDiameter = width - lineWidth
        let radius = circleDiameter / 2.0

        return ZStack {
            // Brilho radial ambiente muito sutil atrás do arco para profundidade imediata
            if value != nil {
                Circle()
                    .fill(theme.heroAmbientGlow(for: dynamicColor))
                    .frame(
                        width: Theme.Sizes.arcAmbientGlowSize,
                        height: Theme.Sizes.arcAmbientGlowSize
                    )
                    .offset(y: VitalTheme.Layout.arcCenterYOffset)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            // Trilha de fundo do arco (~235°)
            OpenBatteryArcShape(
                startAngleDegrees: Self.startAngleDegrees,
                endAngleDegrees: Self.endAngleDegrees
            )
            .stroke(
                theme.arcTrack,
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )
            .frame(width: circleDiameter, height: circleDiameter)
            .offset(y: VitalTheme.Layout.arcCenterYOffset)

            // Trecho ativo preenchido com gradiente luminoso e vibrante (0 até o nível atual)
            if value != nil && clampedProgress > 0.001 {
                OpenBatteryArcShape(
                    startAngleDegrees: Self.startAngleDegrees,
                    endAngleDegrees: Self.endAngleDegrees
                )
                .trim(from: 0, to: clampedProgress)
                .stroke(
                    theme.batteryGradient(for: value),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .shadow(
                    color: dynamicColor.opacity(Theme.Sizes.arcGlowShadowOpacity),
                    radius: Theme.Sizes.arcGlowShadowRadius,
                    x: 0,
                    y: 0
                )
                .frame(width: circleDiameter, height: circleDiameter)
                .offset(y: VitalTheme.Layout.arcCenterYOffset)
                .animation(arcSpringAnimation, value: clampedProgress)
            }

            // Indicador luminoso deslizante na ponta do arco preenchido
            if value != nil {
                ArcSlidingThumbView(
                    progress: clampedProgress,
                    startAngleDegrees: Self.startAngleDegrees,
                    sweepDegrees: VitalTheme.Layout.arcSweepDegrees,
                    arcRadius: radius,
                    dotDiameter: VitalTheme.Layout.arcDotDiameter,
                    haloDiameter: VitalTheme.Layout.arcHaloDiameter,
                    tint: dynamicColor,
                    ringColor: theme.arcThumbRing
                )
                .frame(width: circleDiameter, height: circleDiameter)
                .offset(y: VitalTheme.Layout.arcCenterYOffset)
                .animation(arcSpringAnimation, value: clampedProgress)
            }

            // Número central + botão interativo de Readiness ("Ready >")
            VStack(spacing: Theme.Spacing.xxs) {
                Button(action: onTapScore) {
                    Text(displayText)
                        .font(.system(size: VitalTheme.Layout.arcNumberFontSize, weight: .bold, design: .rounded))
                        .foregroundStyle(dynamicColor)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Bateria Corporal")
                .accessibilityValue(value.map { "\($0) de 100" } ?? "Indisponível")
                .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias da Bateria Corporal")

                Button(action: onTapReadiness) {
                    HStack(spacing: Theme.Spacing.xxs) {
                        Text(value != nil ? readinessStatus.title : "Sem dados")
                            .font(Theme.Typography.headline)
                        VitalSymbol("chevron.right")
                            .font(Theme.Typography.captionBold)
                    }
                    .foregroundStyle(dynamicColor)
                    .padding(.horizontal, Theme.Spacing.sm)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Readiness: \(value != nil ? readinessStatus.title : "Sem dados")")
                .accessibilityHint("Toque para ver a decomposição detalhada dos pontos de Readiness")
            }
            .offset(y: VitalTheme.Layout.arcCenterYOffset + Theme.Spacing.sm)
        }
        .frame(width: width, height: VitalTheme.Layout.arcHeight)
    }

    private var compactArc: some View {
        let diameter = VitalTheme.Layout.arcCompactWidth - VitalTheme.Layout.arcCompactLineWidth
        return Button(action: onTapReadiness) {
            ZStack {
                OpenBatteryArcShape(
                    startAngleDegrees: Self.startAngleDegrees,
                    endAngleDegrees: Self.endAngleDegrees
                )
                .stroke(
                    theme.arcTrack,
                    style: StrokeStyle(lineWidth: VitalTheme.Layout.arcCompactLineWidth, lineCap: .round)
                )
                .frame(width: diameter, height: diameter)

                if value != nil && clampedProgress > 0.001 {
                    OpenBatteryArcShape(
                        startAngleDegrees: Self.startAngleDegrees,
                        endAngleDegrees: Self.endAngleDegrees
                    )
                    .trim(from: 0, to: clampedProgress)
                    .stroke(
                        theme.batteryGradient(for: value),
                        style: StrokeStyle(lineWidth: VitalTheme.Layout.arcCompactLineWidth, lineCap: .round)
                    )
                    .frame(width: diameter, height: diameter)
                    .animation(arcSpringAnimation, value: clampedProgress)
                }

                if value != nil {
                    ArcSlidingThumbView(
                        progress: clampedProgress,
                        startAngleDegrees: Self.startAngleDegrees,
                        sweepDegrees: VitalTheme.Layout.arcSweepDegrees,
                        arcRadius: diameter / 2.0,
                        dotDiameter: Theme.Sizes.accentDotSize,
                        haloDiameter: Theme.Spacing.md,
                        tint: dynamicColor,
                        ringColor: theme.arcThumbRing
                    )
                    .frame(width: diameter, height: diameter)
                    .animation(arcSpringAnimation, value: clampedProgress)
                }

                Text(displayText)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(dynamicColor)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    .offset(y: Theme.Spacing.xxs)
            }
            .frame(width: VitalTheme.Layout.arcCompactWidth, height: VitalTheme.Layout.arcCompactWidth * 0.82)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Readiness e Bateria Corporal")
        .accessibilityValue(value.map { "\($0) de 100, \(readinessStatus.title)" } ?? "Indisponível")
        .accessibilityHint("Toque para abrir detalhes de Readiness")
    }
}
