import SwiftUI

struct VitalSkeletonCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.vitalTheme) private var theme

    let showValueBlock: Bool
    let lineCount: Int

    @State private var isPulsing: Bool = false

    init(showValueBlock: Bool = true, lineCount: Int = 2) {
        self.showValueBlock = showValueBlock
        self.lineCount = max(1, lineCount)
    }

    var body: some View {
        let barRadius = VitalTheme.Radii.pill(for: theme.mode)
        let blockRadius = VitalTheme.Radii.adaptive(Theme.Radius.sm, for: theme.mode)

        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            GeometryReader { geo in
                RoundedRectangle(cornerRadius: barRadius, style: .continuous)
                    .fill(theme.skeletonFill)
                    .frame(
                        width: geo.size.width * Theme.Sizes.skeletonTitleWidthFactor,
                        height: Theme.Sizes.skeletonTitleHeight
                    )
            }
            .frame(height: Theme.Sizes.skeletonTitleHeight)

            if showValueBlock {
                RoundedRectangle(cornerRadius: blockRadius, style: .continuous)
                    .fill(theme.skeletonFill)
                    .frame(height: Theme.Sizes.skeletonValueHeight)
            }

            ForEach(0..<lineCount, id: \.self) { idx in
                GeometryReader { geo in
                    let factor: CGFloat = idx.isMultiple(of: 2) ? 1.0 : Theme.Sizes.skeletonSecondaryWidthFactor
                    RoundedRectangle(cornerRadius: barRadius, style: .continuous)
                        .fill(theme.skeletonFill)
                        .frame(
                            width: geo.size.width * factor,
                            height: Theme.Sizes.skeletonBarHeight
                        )
                }
                .frame(height: Theme.Sizes.skeletonBarHeight)
            }
        }
        .opacity(isPulsing ? Theme.Sizes.mediumFillOpacity : 1.0)
        .vitalCardStyle()
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(
                .easeInOut(duration: Theme.Sizes.skeletonPulseDuration)
                    .repeatForever(autoreverses: true)
            ) {
                isPulsing = true
            }
        }
    }
}

struct LoadingStateView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let message: String
    let cardCount: Int
    @State private var isSpinning: Bool = false

    init(message: String, cardCount: Int = 2) {
        self.message = message
        self.cardCount = max(1, cardCount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                if theme.isEightBit {
                    PixelSpriteView(.stateLoading, size: 28)
                        .scaleEffect(isSpinning ? 1.06 : 0.94)
                        .onAppear {
                            guard !reduceMotion else { return }
                            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                                isSpinning = true
                            }
                        }
                } else {
                    ProgressView()
                        .tint(theme.accent)
                }
                Text(message)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }

            ForEach(0..<cardCount, id: \.self) { index in
                VitalSkeletonCard(
                    showValueBlock: index == 0,
                    lineCount: index == 0 ? 3 : 2
                )
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(message)
    }
}

struct VitalEmptyStateView: View {
    @Environment(\.vitalTheme) private var theme
    let icon: String
    let title: String
    let message: String
    let actionTitle: String?
    let actionIcon: String?
    let action: (() -> Void)?

    init(
        icon: String,
        title: String,
        message: String,
        actionTitle: String? = nil,
        actionIcon: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.actionIcon = actionIcon
        self.action = action
    }

    var body: some View {
        VStack(alignment: .center, spacing: Theme.Spacing.sm) {
            if theme.isEightBit {
                PixelSpriteView(.stateEmpty, size: 64)
            } else {
                VitalSymbol(icon)
                    .font(Theme.Typography.title)
                    .foregroundStyle(theme.accent)
                    .frame(
                        width: Theme.Sizes.emptyStateIconCircleSize,
                        height: Theme.Sizes.emptyStateIconCircleSize
                    )
                    .background(theme.accentSoft)
                    .clipShape(Circle())
            }

            Text(title)
                .vitalFont(.sectionHeader)
                .foregroundStyle(theme.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(message)
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: Theme.Spacing.xs) {
                        if let actionIcon {
                            VitalSymbol(actionIcon)
                        }
                        Text(actionTitle)
                    }
                    .vitalFont(.badge)
                    .foregroundStyle(theme.onAccent)
                    .padding(.horizontal, Theme.Spacing.md)
                    .frame(minHeight: Theme.Sizes.buttonMinHeight)
                    .background(theme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                            .strokeBorder(theme.isEightBit ? theme.pixelOuterBorder : .clear, lineWidth: theme.isEightBit ? 2 : 0)
                    )
                }
                .buttonStyle(.plain)
                .padding(.top, Theme.Spacing.xxs)
            }
        }
        .frame(maxWidth: .infinity)
        .vitalCardStyle(padding: Theme.Spacing.lg)
        .accessibilityElement(children: .contain)
    }
}

struct CalibrationBannerView: View {
    @Environment(\.vitalTheme) private var theme
    let status: CalibrationStatus

    var body: some View {
        switch status {
        case .calibrating(let days, let target):
            bannerBody(
                title: "Calibrando baselines (\(days)/\(target) dias)",
                message: "Coletando histórico inicial com contração Bayesiana (priors Lifelines). Faixas pessoais de 60 dias ficam ativas após 7 dias válidos.",
                progress: Double(days) / Double(max(1, target)),
                badge: status.badgeText,
                tint: theme.warningForeground,
                softBackground: theme.warningSoft
            )
        case .provisional(let days, let target):
            bannerBody(
                title: "Baseline provisório (\(days)/\(target) dias)",
                message: "Baseline pessoal já ativo e em ajuste contínuo conforme novos dias entram na janela móvel de 60 dias.",
                progress: Double(days) / Double(max(1, target)),
                badge: status.badgeText,
                tint: theme.accent,
                softBackground: theme.accentSoft
            )
        case .calibrated:
            EmptyView()
        }
    }

    private func bannerBody(
        title: String,
        message: String,
        progress: Double,
        badge: String,
        tint: Color,
        softBackground: Color
    ) -> some View {
        let clamped = min(max(progress, 0.0), 1.0)
        return VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Spacing.xs) {
                    Label(title, vitalSymbol: "gauge.with.dots.needle.33percent")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                    Spacer(minLength: Theme.Spacing.xs)
                    badgePill(badge, tint: tint, background: softBackground)
                }

                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Label(title, vitalSymbol: "gauge.with.dots.needle.33percent")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                    badgePill(badge, tint: tint, background: softBackground)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(theme.ringTrack)
                    Capsule()
                        .fill(tint)
                        .frame(width: geo.size.width * clamped)
                }
            }
            .frame(height: Theme.Sizes.progressBarHeight)

            Text(message)
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .vitalCardStyle(padding: Theme.Spacing.sm)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(message)")
    }

    private func badgePill(_ text: String, tint: Color, background: Color) -> some View {
        Text(text)
            .font(Theme.Typography.captionBold)
            .foregroundStyle(tint)
            .monospacedDigit()
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(background)
            .clipShape(Capsule())
    }
}

struct VitalErrorBannerView: View {
    @Environment(\.vitalTheme) private var theme
    let title: String
    let message: String
    let onRetry: () -> Void
    let onOpenProfile: (() -> Void)?

    init(
        title: String = "Não foi possível ler algumas métricas",
        message: String,
        onRetry: @escaping () -> Void,
        onOpenProfile: (() -> Void)? = nil
    ) {
        self.title = title
        self.message = message
        self.onRetry = onRetry
        self.onOpenProfile = onOpenProfile
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                VitalSymbol("exclamationmark.triangle.fill")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.errorForeground)

                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(title)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.errorForeground)
                    Text(message)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: Theme.Spacing.xs) {
                Button(action: onRetry) {
                    Label("Tentar Novamente", vitalSymbol: "arrow.clockwise")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.onAccent)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .frame(minHeight: Theme.Sizes.buttonMinHeight)
                        .background(theme.errorForeground)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                if let onOpenProfile {
                    Button(action: onOpenProfile) {
                        Label("Saúde / Perfil", vitalSymbol: "heart.text.square")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.textPrimary)
                            .padding(.horizontal, Theme.Spacing.sm)
                            .frame(minHeight: Theme.Sizes.buttonMinHeight)
                            .background(theme.surface)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(Theme.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.errorSoft)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                .strokeBorder(theme.errorForeground, lineWidth: Theme.Sizes.borderWidth)
        )
    }
}
