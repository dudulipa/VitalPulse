import SwiftUI

struct ReadinessSheetView: View {
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var summaryColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.xs)]
        }
        return [GridItem(.adaptive(minimum: Theme.Sizes.minCompactColumnWidth), spacing: Theme.Spacing.xs)]
    }

    var body: some View {
        let breakdown = ReadinessEngine.buildBreakdown(
            summary: appState.computedSummary,
            rawMetrics: appState.rawMetrics,
            hasBiometricData: appState.currentDayHasBiometricData
        )
        let accentColor = VitalTheme.Palette.readinessColor(for: breakdown.score)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    heroCard(breakdown: breakdown, accentColor: accentColor)

                    if breakdown.score != nil {
                        batterySummarySection(breakdown: breakdown)
                        decompositionSection(breakdown: breakdown)
                    } else {
                        VitalEmptyStateView(
                            icon: "applewatch.slash",
                            title: "Readiness indisponível",
                            message: "Sem leituras suficientes em \(appState.formattedSelectedDate) para decompor os pontos de prontidão."
                        )
                    }
                }
                .padding(Theme.Spacing.md)
            }
            .background(VitalTheme.Palette.canvasBackground)
            .navigationTitle("Readiness")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar") {
                        dismiss()
                    }
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.accent)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Hero Card

    private func heroCard(breakdown: ReadinessBreakdown, accentColor: Color) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Prontidão • \(appState.formattedSelectedDate)")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)

                    HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                        Text(breakdown.score.map(String.init) ?? "--")
                            .font(.system(size: VitalTheme.Layout.readinessHeroFontSize, weight: .bold, design: .rounded))
                            .foregroundStyle(accentColor)
                            .monospacedDigit()
                        Text("/ 100")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }

                Spacer(minLength: Theme.Spacing.xs)

                Text(breakdown.score != nil ? breakdown.status.title : "Sem dados")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(accentColor)
                    .padding(.horizontal, Theme.Spacing.sm)
                    .padding(.vertical, Theme.Spacing.xs)
                    .background(accentColor.opacity(0.15))
                    .clipShape(Capsule())
            }

            Text(breakdown.summaryHeadline)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .vitalInnerCard()
    }

    // MARK: - Resumo Charged / Drained / Left

    private func batterySummarySection(breakdown: ReadinessBreakdown) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Bateria Corporal")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            LazyVGrid(columns: summaryColumns, spacing: Theme.Spacing.xs) {
                batteryMiniCard(
                    title: "Charged",
                    value: "+\(breakdown.batteryCharged)",
                    color: VitalTheme.Palette.readinessReady,
                    metric: .bodyBatteryCharged
                )
                batteryMiniCard(
                    title: "Drained",
                    value: "-\(breakdown.batteryDrained)",
                    color: VitalTheme.Palette.readinessRecover,
                    metric: .bodyBatteryDrained
                )
                batteryMiniCard(
                    title: "Left",
                    value: "\(breakdown.batteryLeft)",
                    color: VitalTheme.Palette.readinessColor(for: breakdown.batteryLeft),
                    metric: .bodyBatteryLeft
                )
            }
        }
        .vitalOuterSection()
    }

    private func batteryMiniCard(
        title: String,
        value: String,
        color: Color,
        metric: HistoryMetricKind
    ) -> some View {
        Button {
            dismiss()
            appState.openHistory(
                for: metric,
                inputs: appState.computedSummary?.bodyBattery.inputsBreakdown ?? []
            )
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Text(value)
                    .font(Theme.Typography.metricValue)
                    .foregroundStyle(color)
                    .monospacedDigit()
            }
            .vitalInnerCard(padding: Theme.Spacing.sm)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Decomposição dos Pontos

    private func decompositionSection(breakdown: ReadinessBreakdown) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Decomposição dos Pontos")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            VStack(spacing: Theme.Spacing.xs) {
                ForEach(breakdown.components) { item in
                    componentRow(item)
                }
            }

            Text("Aproximação transparente baseada no seu histórico de 30 dias em Shared/Engines (ver Formulas.md).")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.Spacing.xxs)
        }
        .vitalOuterSection()
    }

    private func componentRow(_ item: ReadinessComponentItem) -> some View {
        let badgeColor = badgeColorForItem(item)
        let deltaColor: Color = {
            if item.pointsDelta > 0 { return VitalTheme.Palette.readinessReady }
            if item.pointsDelta < 0 { return VitalTheme.Palette.readinessRecover }
            return Theme.Colors.textSecondary
        }()
        let deltaText = item.pointsDelta > 0 ? "+\(item.pointsDelta) pts" : "\(item.pointsDelta) pts"

        return HStack(spacing: Theme.Spacing.sm) {
            Image(systemName: item.symbolName)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(VitalTheme.Palette.badgeForeground)
                .frame(width: VitalTheme.Layout.vitalBadgeSize, height: VitalTheme.Layout.vitalBadgeSize)
                .background(badgeColor)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(item.title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(item.detailText)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: Theme.Spacing.xs)

            VStack(alignment: .trailing, spacing: Theme.Spacing.xxs) {
                Text(item.valueText)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
                Text(deltaText)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(deltaColor)
                    .monospacedDigit()
            }
        }
        .vitalInnerCard(padding: Theme.Spacing.sm)
    }

    private func badgeColorForItem(_ item: ReadinessComponentItem) -> Color {
        switch item.id {
        case "readiness_sleep": return VitalTheme.Palette.badgeSleep
        case "readiness_hrv": return VitalTheme.Palette.badgeHRV
        case "readiness_hr": return VitalTheme.Palette.badgeSleepHR
        case "readiness_fatigue": return VitalTheme.Palette.badgeFatigue
        default: return Theme.Colors.accent
        }
    }
}
