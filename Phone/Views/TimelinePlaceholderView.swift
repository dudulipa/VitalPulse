import SwiftUI

struct TimelinePlaceholderView: View {
    let appState: AppState

    private let previewBarRatios: [CGFloat] = [
        0.52, 0.64, 0.78, 0.88, 0.94, 0.90,
        0.84, 0.76, 0.70, 0.65, 0.61, 0.58
    ]

    private var summaryColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minCompactColumnWidth), spacing: Theme.Spacing.sm)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Timeline")
                    .font(Theme.Typography.largeTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text("Fluxo de energia 24h • Fase A5")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            LazyVGrid(columns: summaryColumns, spacing: Theme.Spacing.sm) {
                energyCard(
                    title: "Charged",
                    value: appState.isMockMode ? "+46" : "--",
                    caption: "Recuperado no sono",
                    color: Theme.Colors.batteryHigh,
                    icon: "arrow.up.right.circle.fill"
                )
                energyCard(
                    title: "Drained",
                    value: appState.isMockMode ? "-24" : "--",
                    caption: "Gasto ao longo do dia",
                    color: Theme.Colors.batteryLow,
                    icon: "arrow.down.right.circle.fill"
                )
                energyCard(
                    title: "Left",
                    value: appState.isMockMode ? "\(appState.batteryDisplayText)%" : "--",
                    caption: "Reserva estimada",
                    color: Theme.Colors.accent,
                    icon: "bolt.circle.fill"
                )
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack {
                    Text("Curva da Bateria (24h)")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("Fase A5")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                HStack(alignment: .bottom, spacing: Theme.Spacing.xs) {
                    ForEach(Array(previewBarRatios.enumerated()), id: \.offset) { _, ratio in
                        RoundedRectangle(cornerRadius: Theme.Radius.pill, style: .continuous)
                            .fill(
                                appState.isMockMode
                                    ? Theme.Colors.batteryHigh.opacity(Theme.Sizes.mediumFillOpacity)
                                    : Theme.Colors.skeletonFill
                            )
                            .frame(
                                maxWidth: .infinity,
                                minHeight: Theme.Sizes.skeletonBarHeight,
                                maxHeight: Theme.Sizes.barBaseHeight * ratio
                            )
                    }
                }
                .frame(height: Theme.Sizes.chartPlaceholderHeight, alignment: .bottom)
                .padding(Theme.Spacing.sm)
                .background(Theme.Colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

                HStack {
                    Text("00:00")
                    Spacer()
                    Text("06:00")
                    Spacer()
                    Text("12:00")
                    Spacer()
                    Text("18:00")
                    Spacer()
                    Text("23:59")
                }
                .font(Theme.Typography.captionBold)
                .foregroundStyle(Theme.Colors.textSecondary)
            }
            .vitalCard()
        }
    }

    private func energyCard(
        title: String,
        value: String,
        caption: String,
        color: Color,
        icon: String
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(spacing: Theme.Spacing.xxs) {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Text(title)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            Text(value)
                .font(Theme.Typography.metricValue)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            Text(caption)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(2)
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .vitalCard(padding: Theme.Spacing.sm)
    }
}
