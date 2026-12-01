import SwiftUI

struct GlobalHeaderView: View {
    @Bindable var appState: AppState
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var isCompactLandscape: Bool {
        verticalSizeClass == .compact
    }

    var body: some View {
        VitalGlassContainer(spacing: Theme.Spacing.sm) {
            Group {
                if isCompactLandscape {
                    compactLandscapeHeader
                } else {
                    regularPortraitHeader
                }
            }
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.top, Theme.Spacing.xs)
            .padding(.bottom, isCompactLandscape ? Theme.Spacing.xs : Theme.Spacing.sm)
            .background(Theme.Colors.headerBackground)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: appState.selectedDayKey)
    }

    // MARK: - Portrait Header (Liquid Glass Controls + Prominent 235° Battery Arc)

    private var regularPortraitHeader: some View {
        VStack(spacing: Theme.Spacing.xs) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                leftSlot
                    .frame(minWidth: VitalTheme.Layout.glassControlSize, alignment: .leading)

                Spacer(minLength: Theme.Spacing.xs)

                dateSelectorBar

                Spacer(minLength: Theme.Spacing.xs)

                profileButton
            }

            BodyBatteryArcView(
                value: appState.batteryPreviewValue,
                progress: appState.batteryProgress,
                displayText: appState.batteryDisplayText,
                isCompact: false,
                onTapScore: {
                    appState.openHistory(
                        for: .bodyBatteryLeft,
                        inputs: appState.computedSummary?.bodyBattery.inputsBreakdown ?? []
                    )
                },
                onTapReadiness: {
                    appState.isReadinessSheetPresented = true
                }
            )
            .padding(.top, Theme.Spacing.xxs)
        }
    }

    // MARK: - Compact Landscape Header

    private var compactLandscapeHeader: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            BodyBatteryArcView(
                value: appState.batteryPreviewValue,
                progress: appState.batteryProgress,
                displayText: appState.batteryDisplayText,
                isCompact: true,
                onTapScore: {
                    appState.openHistory(
                        for: .bodyBatteryLeft,
                        inputs: appState.computedSummary?.bodyBattery.inputsBreakdown ?? []
                    )
                },
                onTapReadiness: {
                    appState.isReadinessSheetPresented = true
                }
            )

            if appState.isMockMode {
                mockBadge
            }

            Spacer(minLength: Theme.Spacing.xs)

            dateSelectorBar

            Spacer(minLength: Theme.Spacing.xs)

            profileButton
        }
    }

    // MARK: - Liquid Glass Controls

    private var mockBadge: some View {
        Text("MOCK")
            .font(Theme.Typography.captionBold)
            .foregroundStyle(Theme.Colors.mockBadgeForeground)
            .lineLimit(1)
            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(Theme.Colors.mockBadgeBackground)
            .clipShape(Capsule())
            .accessibilityLabel("Modo de dados simulados ativo")
    }

    @ViewBuilder
    private var leftSlot: some View {
        if appState.isMockMode {
            mockBadge
        } else {
            Color.clear
                .frame(width: VitalTheme.Layout.glassControlSize, height: VitalTheme.Layout.glassControlSize)
                .accessibilityHidden(true)
        }
    }

    private var profileButton: some View {
        Button {
            appState.isProfileSheetPresented = true
        } label: {
            Image(systemName: "person.crop.circle")
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.Colors.textPrimary)
                .frame(
                    width: VitalTheme.Layout.glassControlSize,
                    height: VitalTheme.Layout.glassControlSize
                )
                .vitalLiquidGlass(in: Circle(), interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Perfil, Metas e Backup")
        .accessibilityHint("Abre metas pessoais, exportação JSON e ferramentas de diagnóstico")
    }

    private var dateSelectorBar: some View {
        HStack(spacing: Theme.Spacing.xs) {
            Button {
                appState.goToPreviousDay()
            } label: {
                Image(systemName: "chevron.left")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .frame(
                        width: Theme.Sizes.dateNavButtonSize,
                        height: Theme.Sizes.dateNavButtonSize
                    )
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dia anterior")
            .accessibilityHint("Retrocede um dia na data selecionada")

            Text(appState.formattedSelectedDate)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                .frame(minWidth: Theme.Sizes.headerSideSlotWidth)
                .accessibilityLabel("Data selecionada: \(appState.formattedSelectedDate)")

            Button {
                appState.goToNextDay()
            } label: {
                Image(systemName: "chevron.right")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .opacity(appState.isToday ? Theme.Sizes.disabledOpacity : 1)
                    .frame(
                        width: Theme.Sizes.dateNavButtonSize,
                        height: Theme.Sizes.dateNavButtonSize
                    )
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(appState.isToday)
            .accessibilityLabel("Próximo dia")
            .accessibilityHint(appState.isToday ? "Você já está no dia de hoje" : "Avança um dia na data selecionada")
        }
        .padding(.horizontal, Theme.Spacing.xs)
        .padding(.vertical, Theme.Spacing.xxs)
        .vitalLiquidGlass(in: Capsule(), interactive: true)
    }
}
