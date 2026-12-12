import SwiftUI

/// Barra superior flutuante em Liquid Glass nativo contendo o botão do Assistente de IA
/// (com o selo `"MOCK"` quando ativo), o seletor pílula `< Hoje >` e o botão de Perfil.
struct TopNavigationBarView: View {
    @Bindable var appState: AppState
    @Environment(\.vitalTheme) private var theme

    var body: some View {
        VitalGlassContainer(spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                leftSlot
                    .frame(minWidth: VitalTheme.Layout.glassControlSize, alignment: .leading)

                Spacer(minLength: Theme.Spacing.xs)

                dateSelectorBar

                Spacer(minLength: Theme.Spacing.xs)

                profileButton
            }
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.top, Theme.Spacing.xs)
            .padding(.bottom, Theme.Spacing.xs)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: appState.selectedDayKey)
    }

    // MARK: - Liquid Glass Controls

    private var mockBadge: some View {
        Text("MOCK")
            .vitalFont(.badge)
            .foregroundStyle(theme.mockBadgeForeground)
            .lineLimit(1)
            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(theme.mockBadgeBackground)
            .clipShape(RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    .strokeBorder(theme.isEightBit ? theme.pixelInnerHighlight : .clear, lineWidth: theme.isEightBit ? 1.5 : 0)
            )
            .accessibilityLabel("Modo de dados simulados ativo")
    }

    private var leftSlot: some View {
        HStack(spacing: Theme.Spacing.xs) {
            assistantButton
            if appState.isMockMode {
                mockBadge
            }
        }
    }

    private var assistantButton: some View {
        Button {
            appState.isAssistantSheetPresented = true
        } label: {
            Group {
                if theme.isEightBit {
                    PixelSpriteView(.iconAI, size: 22)
                } else {
                    VitalSymbol("sparkles")
                        .font(Theme.Typography.title)
                        .foregroundStyle(theme.accent)
                }
            }
            .frame(
                width: VitalTheme.Layout.glassControlSize,
                height: VitalTheme.Layout.glassControlSize
            )
            .vitalGlassCircle(interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Assistente de IA")
        .accessibilityHint("Abre o chat para perguntar sobre seus dados de saúde")
    }

    private var profileButton: some View {
        Button {
            appState.isProfileSheetPresented = true
        } label: {
            VitalSymbol("person.crop.circle")
                .font(Theme.Typography.title)
                .foregroundStyle(theme.textPrimary)
                .frame(
                    width: VitalTheme.Layout.glassControlSize,
                    height: VitalTheme.Layout.glassControlSize
                )
                .vitalGlassCircle(interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Perfil, Metas e Backup")
        .accessibilityHint("Abre aparência, metas pessoais, exportação JSON e ferramentas de diagnóstico")
    }

    private var dateSelectorBar: some View {
        HStack(spacing: Theme.Spacing.xs) {
            Button {
                appState.goToPreviousDay()
            } label: {
                VitalSymbol("chevron.left")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textPrimary)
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
                .foregroundStyle(theme.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                .frame(minWidth: Theme.Sizes.headerSideSlotWidth)
                .accessibilityLabel("Data selecionada: \(appState.formattedSelectedDate)")

            Button {
                appState.goToNextDay()
            } label: {
                VitalSymbol("chevron.right")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textPrimary)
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
        .vitalGlassCapsule(interactive: true)
    }
}

/// Bloco da Bateria Corporal em arco 235° posicionado dentro do ScrollView principal
/// para acompanhar a rolagem suavemente sem cortar os cards abaixo.
struct BodyBatteryHeroView: View {
    @Bindable var appState: AppState
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var isCompactLandscape: Bool {
        verticalSizeClass == .compact
    }

    var body: some View {
        HStack {
            Spacer(minLength: 0)

            BodyBatteryArcView(
                value: appState.batteryPreviewValue,
                progress: appState.batteryProgress,
                displayText: appState.batteryDisplayText,
                isCompact: isCompactLandscape,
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

            Spacer(minLength: 0)
        }
        .padding(.top, Theme.Spacing.xxs)
        .padding(.bottom, Theme.Spacing.xs)
    }
}
