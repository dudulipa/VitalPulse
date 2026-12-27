import SwiftUI

/// Cabeçalho flutuante das quatro abas em Liquid Glass: dia (anterior, calendário, próximo) à esquerda;
/// status, assistente de IA e perfil à direita.
struct TopNavigationBarView: View {
    @Bindable var appState: AppState
    @Environment(\.vitalTheme) private var theme

    var body: some View {
        VitalGlassContainer(spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                dayCapsule
                Spacer(minLength: Theme.Spacing.xs)
                actionsCapsule
            }
        }
        // Fora do contêiner de vidro, que desenharia o selo por baixo da cápsula.
        .overlay(alignment: .bottomLeading) {
            if appState.isMockMode {
                mockBadge.offset(x: Theme.Spacing.lg, y: 8)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: appState.selectedDayKey)
    }

    // MARK: - Dia

    private var dayCapsule: some View {
        HStack(spacing: 0) {
            dayButton("chevron.left", label: "Dia anterior", hint: "Retrocede um dia na data selecionada") {
                appState.goToPreviousDay()
            }

            Button {
                appState.isDatePickerSheetPresented = true
            } label: {
                HStack(spacing: Theme.Spacing.xxs) {
                    Text(dayLabel)
                        .liveLabel(15)
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    if isLoading {
                        if theme.isEightBit {
                            PixelSpriteView(.stateLoading, size: 16)
                        } else {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(theme.textPrimary)
                        }
                    } else {
                        VitalSymbol("chevron.down")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.textSecondary)
                    }
                }
                .frame(minHeight: Theme.Sizes.buttonMinHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Data selecionada: \(appState.formattedFullLongDate)")
            .accessibilityValue(isLoading ? "Atualizando dados" : "")
            .accessibilityHint("Toque para escolher outro dia")

            dayButton(
                "chevron.right",
                label: "Próximo dia",
                hint: appState.isToday ? "Você já está no dia de hoje" : "Avança um dia na data selecionada"
            ) {
                appState.goToNextDay()
            }
            .opacity(appState.isToday ? Theme.Sizes.disabledOpacity : 1)
            .disabled(appState.isToday)
        }
        .padding(.horizontal, Theme.Spacing.xxs)
        .vitalGlassCapsule(interactive: true)
    }

    private var isLoading: Bool {
        appState.isLoadingRawMetrics || appState.isLoadingHistory || appState.isLoadingActivityWorkouts
    }

    /// "Hoje, 24 dez", "Ontem, 23 dez" ou "Sex, 18 dez".
    private var dayLabel: String {
        let day = appState.formattedHeaderDayLabel
        let short = day == "Hoje" || day == "Ontem" ? day : String(day.prefix(3))
        return "\(short), \(appState.formattedHeaderDayMonth)"
    }

    private func dayButton(_ symbol: String, label: String, hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VitalSymbol(symbol)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.textPrimary)
                .frame(width: 32, height: Theme.Sizes.buttonMinHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }

    private var mockBadge: some View {
        Text("MOCK")
            .vitalFont(.badge)
            .foregroundStyle(theme.liveInk)
            .fixedSize()
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, 1)
            .background(theme.liveFill(.violet), in: theme.pillShape)
            .accessibilityLabel("Modo de dados simulados ativo")
            .allowsHitTesting(false)
    }

    // MARK: - Ações

    private var actionsCapsule: some View {
        let status = appState.effectiveActivityStatus
        return HStack(spacing: 0) {
            actionButton(
                status.symbolName,
                color: theme.activityStatusColor(for: status),
                label: "Status de atividade: \(status.title)",
                hint: "Toque para alterar entre Ativo, Doente, Lesionado ou Em Pausa"
            ) {
                appState.isActivityStatusSheetPresented = true
            }
            actionButton(
                "sparkles",
                label: "Assistente de IA",
                hint: "Abre o chat para perguntar sobre seus dados de saúde"
            ) {
                appState.isAssistantSheetPresented = true
            }
            Button {
                appState.isProfileSheetPresented = true
            } label: {
                Group {
                    if let initials = appState.localProfile.initials {
                        Text(initials)
                            .liveLabel(13, weight: .heavy)
                            .foregroundStyle(theme.onAccent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(width: 30, height: 30)
                            .background(theme.accent, in: theme.pillShape)
                    } else {
                        VitalSymbol("person.crop.circle")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.textPrimary)
                    }
                }
                .frame(width: 40, height: Theme.Sizes.buttonMinHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Perfil, Metas e Backup")
            .accessibilityHint("Abre aparência, metas pessoais, exportação JSON e ferramentas de diagnóstico")
        }
        .padding(.horizontal, Theme.Spacing.xxs)
        .vitalGlassCapsule(interactive: true)
    }

    private func actionButton(
        _ symbol: String,
        color: Color? = nil,
        label: String,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VitalSymbol(symbol)
                .font(Theme.Typography.headline)
                .foregroundStyle(color ?? theme.textPrimary)
                .frame(width: 40, height: Theme.Sizes.buttonMinHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }
}

// MARK: - Calendário

/// Escolha do dia: atalhos e calendário gráfico. Abre pelo cabeçalho de qualquer aba.
struct DayPickerSheet: View {
    @Bindable var appState: AppState
    @Environment(\.vitalTheme) private var theme

    var body: some View {
        let todayStart = Calendar.current.startOfDay(for: Date())
        let dateBinding = Binding<Date>(
            get: { appState.selectedDate },
            set: { newDate in
                appState.selectedDate = min(Calendar.current.startOfDay(for: newDate), todayStart)
            }
        )

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: Theme.Spacing.sm) {
                    HStack(spacing: Theme.Spacing.xs) {
                        dayShortcut("Dia anterior", leadingSymbol: "chevron.left") { appState.goToPreviousDay() }
                        dayShortcut("Hoje", isSelected: appState.isToday) { appState.selectedDate = todayStart }
                        dayShortcut("Próximo", trailingSymbol: "chevron.right") { appState.goToNextDay() }
                            .disabled(appState.isToday)
                    }
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.top, Theme.Spacing.xs)

                    DatePicker(
                        "Selecionar data",
                        selection: dateBinding,
                        in: ...todayStart,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .tint(theme.accent)
                    .padding(.horizontal, Theme.Spacing.md)
                }
                .padding(.bottom, Theme.Spacing.md)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(theme.background.ignoresSafeArea())
            .navigationTitle("Escolher Data")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") {
                        appState.isDatePickerSheetPresented = false
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.height(480), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    private func dayShortcut(
        _ title: String,
        leadingSymbol: String? = nil,
        trailingSymbol: String? = nil,
        isSelected: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let leadingSymbol { VitalSymbol(leadingSymbol).font(Theme.Typography.captionBold) }
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                if let trailingSymbol { VitalSymbol(trailingSymbol).font(Theme.Typography.captionBold) }
            }
            .font(Theme.Typography.subheadline)
        }
        .buttonStyle(DayShortcutStyle(isSelected: isSelected))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct DayShortcutStyle: ButtonStyle {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isSelected ? theme.onAccent : theme.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .padding(.horizontal, 8)
            .background(isSelected ? theme.accent : theme.surfaceElevated, in: theme.pillShape)
            .overlay {
                theme.pillShape.strokeBorder(
                    isSelected ? theme.accent.opacity(0.45) : theme.border,
                    lineWidth: Theme.Sizes.softBorderWidth
                )
            }
            .contentShape(theme.pillShape)
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : Theme.Sizes.disabledOpacity)
    }
}
