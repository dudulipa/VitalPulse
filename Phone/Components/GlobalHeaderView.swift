import SwiftUI

struct GlobalHeaderView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                leftSlot
                    .frame(width: Theme.Sizes.headerSideSlotWidth, alignment: .leading)

                Spacer(minLength: Theme.Spacing.xs)

                Button {
                    appState.openHistory(
                        for: .bodyBatteryLeft,
                        inputs: appState.computedSummary?.bodyBattery.inputsBreakdown ?? []
                    )
                } label: {
                    BodyBatteryRingView(
                        value: appState.batteryPreviewValue,
                        progress: appState.batteryProgress,
                        displayText: appState.batteryDisplayText
                    )
                }
                .buttonStyle(.plain)
                .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias da Bateria Corporal")

                Spacer(minLength: Theme.Spacing.xs)

                profileButton
                    .frame(width: Theme.Sizes.headerSideSlotWidth, alignment: .trailing)
            }

            dateSelectorBar
        }
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.top, Theme.Spacing.xs)
        .padding(.bottom, Theme.Spacing.sm)
        .background(Theme.Colors.headerBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.Colors.border)
                .frame(height: Theme.Sizes.borderWidth)
        }
    }

    @ViewBuilder
    private var leftSlot: some View {
        if appState.isMockMode {
            Text("MOCK")
                .font(Theme.Typography.captionBold)
                .foregroundStyle(Theme.Colors.mockBadgeForeground)
                .padding(.horizontal, Theme.Spacing.xs)
                .padding(.vertical, Theme.Spacing.xxs)
                .background(Theme.Colors.mockBadgeBackground)
                .clipShape(Capsule())
                .accessibilityLabel("Modo de dados simulados ativo")
        } else {
            Color.clear
                .frame(height: Theme.Sizes.iconButtonDiameter)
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
                    width: Theme.Sizes.iconButtonDiameter,
                    height: Theme.Sizes.iconButtonDiameter
                )
                .background(Theme.Colors.surface)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Perfil, Metas e Diagnóstico")
    }

    private var dateSelectorBar: some View {
        HStack(spacing: Theme.Spacing.md) {
            Button {
                appState.goToPreviousDay()
            } label: {
                Image(systemName: "chevron.left")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .frame(
                        width: Theme.Sizes.dateNavButtonSize,
                        height: Theme.Sizes.dateNavButtonSize
                    )
                    .background(Theme.Colors.surface)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dia anterior")

            Text(appState.formattedSelectedDate)
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                .frame(minWidth: Theme.Sizes.headerSideSlotWidth)

            Button {
                appState.goToNextDay()
            } label: {
                Image(systemName: "chevron.right")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .opacity(appState.isToday ? Theme.Sizes.disabledOpacity : 1)
                    .frame(
                        width: Theme.Sizes.dateNavButtonSize,
                        height: Theme.Sizes.dateNavButtonSize
                    )
                    .background(Theme.Colors.surface)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
                    )
            }
            .buttonStyle(.plain)
            .disabled(appState.isToday)
            .accessibilityLabel("Próximo dia")
        }
    }
}
