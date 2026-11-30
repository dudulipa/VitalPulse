import SwiftUI

struct StressPlaceholderView: View {
    let appState: AppState

    private let curveRatios: [(CGFloat, Color)] = [
        (0.22, Theme.Colors.stressCalm),
        (0.18, Theme.Colors.stressCalm),
        (0.32, Theme.Colors.stressCalm),
        (0.48, Theme.Colors.stressModerate),
        (0.66, Theme.Colors.stressModerate),
        (0.82, Theme.Colors.stressHigh),
        (0.55, Theme.Colors.stressModerate),
        (0.38, Theme.Colors.stressCalm),
        (0.44, Theme.Colors.stressModerate),
        (0.28, Theme.Colors.stressCalm)
    ]

    private var summaryColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minCompactColumnWidth), spacing: Theme.Spacing.sm)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Stress")
                    .font(Theme.Typography.largeTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text("Carga autonômica (0–100) • Fase A5")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            LazyVGrid(columns: summaryColumns, spacing: Theme.Spacing.sm) {
                stressStatCard(
                    title: "Lowest",
                    value: appState.isMockMode ? "16" : "--",
                    badge: "Calmo",
                    color: Theme.Colors.stressCalm
                )
                stressStatCard(
                    title: "Atual",
                    value: appState.isMockMode ? "34" : "--",
                    badge: "Moderado",
                    color: Theme.Colors.stressModerate
                )
                stressStatCard(
                    title: "Highest",
                    value: appState.isMockMode ? "78" : "--",
                    badge: "Alto",
                    color: Theme.Colors.stressHigh
                )
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack {
                    Text("Curva de Stress (0–100)")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("Fase A5")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                HStack(alignment: .bottom, spacing: Theme.Spacing.xs) {
                    ForEach(Array(curveRatios.enumerated()), id: \.offset) { _, sample in
                        RoundedRectangle(cornerRadius: Theme.Radius.pill, style: .continuous)
                            .fill(
                                appState.isMockMode
                                    ? sample.1.opacity(Theme.Sizes.mediumFillOpacity)
                                    : Theme.Colors.skeletonFill
                            )
                            .frame(
                                maxWidth: .infinity,
                                minHeight: Theme.Sizes.skeletonBarHeight,
                                maxHeight: Theme.Sizes.barBaseHeight * sample.0
                            )
                    }
                }
                .frame(height: Theme.Sizes.chartPlaceholderHeight, alignment: .bottom)
                .padding(Theme.Spacing.sm)
                .background(Theme.Colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

                HStack(spacing: Theme.Spacing.md) {
                    legendDot(label: "Calmo", color: Theme.Colors.stressCalm)
                    legendDot(label: "Moderado", color: Theme.Colors.stressModerate)
                    legendDot(label: "Alto", color: Theme.Colors.stressHigh)
                }
            }
            .vitalCard()
        }
    }

    private func stressStatCard(
        title: String,
        value: String,
        badge: String,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(title)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)

            Text(value)
                .font(Theme.Typography.metricValue)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            HStack(spacing: Theme.Spacing.xxs) {
                Circle()
                    .fill(color)
                    .frame(width: Theme.Sizes.accentDotSize, height: Theme.Sizes.accentDotSize)
                Text(badge)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            }
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .vitalCard(padding: Theme.Spacing.sm)
    }

    private func legendDot(label: String, color: Color) -> some View {
        HStack(spacing: Theme.Spacing.xxs) {
            Circle()
                .fill(color)
                .frame(width: Theme.Sizes.accentDotSize, height: Theme.Sizes.accentDotSize)
            Text(label)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
    }
}
