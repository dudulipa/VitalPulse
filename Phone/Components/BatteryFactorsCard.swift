import SwiftUI

/// Confiança do cálculo com o motivo real, fatores que mais pesaram e o fechamento do dia.
struct BatteryFactorsCard: View {
    @Environment(\.vitalTheme) private var theme
    let battery: BodyBatteryResult

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Fatores do Dia")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                confidenceBadge
            }

            if let reason = battery.confidenceReason {
                Text(reason)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !battery.topContributors.isEmpty {
                VStack(spacing: 0) {
                    ForEach(battery.topContributors) { item in
                        contributorRow(item)
                        VitalHairlineDivider()
                    }
                }
            }

            HStack(spacing: Theme.Spacing.xs) {
                Text("Fechamento")
                    .foregroundStyle(theme.textSecondary)
                Spacer(minLength: Theme.Spacing.xs)
                Text(battery.balanceEquation)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
            }
            .font(Theme.Typography.subheadline)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Fechamento do dia")
            .accessibilityValue("Começou em \(battery.startLevel), ganhou \(battery.charged), gastou \(battery.drained) e está em \(battery.left)%")

            if let divergence = battery.divergenceHighlight {
                Text(divergence)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .vitalCard(cornerRadius: Theme.Radius.grouped)
    }

    private func contributorRow(_ item: BatteryContributor) -> some View {
        let tint = item.pointsDelta >= 0 ? theme.chargeStripActive : theme.chartWorkoutBar
        return HStack(spacing: Theme.Spacing.sm) {
            ThemedIcon(
                sfSymbol: item.symbolName,
                pixelAsset: PixelAsset.forSymbol(item.symbolName) ?? .iconBattery,
                size: 18,
                sfSize: 14,
                weight: .semibold
            )
            .foregroundStyle(tint)
            .frame(width: 24)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.label)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)
                if let detail = item.detailText {
                    Text(detail)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                }
            }

            Spacer(minLength: Theme.Spacing.xs)

            Text(item.formattedDelta)
                .font(Theme.Typography.subheadline)
                .fontWeight(.bold)
                .foregroundStyle(tint)
                .monospacedDigit()
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .combine)
    }

    private var confidenceBadge: some View {
        let colors: (ink: Color, fill: Color) = switch battery.confidenceLevel {
        case .high: (theme.liveBadgeForeground, theme.liveBadgeBackground)
        case .medium: (theme.accent, theme.accentSoft)
        case .low, .calibrating: (theme.warningForeground, theme.warningSoft)
        }
        return Text(battery.confidenceLevel.badgeText)
            .font(Theme.Typography.captionBold)
            .foregroundStyle(colors.ink)
            .monospacedDigit()
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(colors.fill, in: theme.pillShape)
    }
}
