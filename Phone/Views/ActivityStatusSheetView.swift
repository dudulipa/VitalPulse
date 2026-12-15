import SwiftUI

/// Modal translúcida para escolher o Status de Atividade atual (`Ativo`, `Doente`, `Lesionado`, `Em Pausa`)
/// e sua duração (`Até alterar`, `Apenas hoje`, ou data específica).
struct ActivityStatusSheetView: View {
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedStatus: ActivityStatus
    @State private var selectedDuration: ActivityStatusDuration
    @State private var customDate: Date
    @State private var isCustomDatePickerExpanded: Bool = false

    init(appState: AppState) {
        self.appState = appState
        let currentRecord = appState.activityStatusRecord
        _selectedStatus = State(initialValue: currentRecord.effectiveStatus(on: appState.selectedDate))
        _selectedDuration = State(initialValue: currentRecord.duration)
        if case .untilDate(let date) = currentRecord.duration {
            _customDate = State(initialValue: max(date, Calendar.current.startOfDay(for: Date())))
        } else {
            let tomorrow = Calendar.current.date(byAdding: .day, value: 3, to: Date()) ?? Date()
            _customDate = State(initialValue: tomorrow)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            topHeaderBar
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.top, Theme.Spacing.md)
                .padding(.bottom, Theme.Spacing.md)

            ScrollView(showsIndicators: false) {
                VStack(spacing: Theme.Spacing.sm) {
                    ForEach(ActivityStatus.allCases) { status in
                        statusPillCard(status)
                    }

                    keepStatusPillBar
                        .padding(.top, Theme.Spacing.xs)

                    if isCustomDatePickerExpanded {
                        customDatePickerCard
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    Text("O VitalPulse adapta os insights de bem-estar e o Assistente de IA ao seu momento atual — sem substituir orientação médica.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.top, Theme.Spacing.xs)
                }
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.bottom, Theme.Spacing.lg)
            }
        }
        .background(sheetBackdrop)
        .presentationDetents([.fraction(0.68), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
        .sensoryFeedback(.selection, trigger: selectedStatus)
    }

    private var sheetBackdrop: some View {
        ZStack {
            theme.background.opacity(theme.mode == .light ? 0.94 : 0.96)
            if theme.mode == .light {
                Rectangle().fill(.ultraThinMaterial).opacity(0.45)
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - Top Bar (X | Status de Atividade | ✓)

    private var topHeaderBar: some View {
        VitalGlassContainer(spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                        .frame(width: 40, height: 40)
                        .vitalGlassCircle(interactive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fechar")

                Spacer(minLength: Theme.Spacing.xs)

                Text("Status de Atividade")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer(minLength: Theme.Spacing.xs)

                Button {
                    saveAndDismiss()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(theme.textPrimary)
                        .frame(width: 40, height: 40)
                        .vitalGlassCircle(interactive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Confirmar status de atividade")
            }
        }
    }

    // MARK: - Wide Pill Option Cards

    private func statusPillCard(_ status: ActivityStatus) -> some View {
        let isSelected = selectedStatus == status
        let tint = theme.activityStatusColor(for: status)
        let shadow = theme.cardShadow

        return Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.84)) {
                selectedStatus = status
            }
        } label: {
            HStack(spacing: Theme.Spacing.sm) {
                // Colored circular emblem on the left
                ZStack {
                    Circle()
                        .fill(tint.opacity(theme.mode == .light ? 0.16 : 0.22))
                    Image(systemName: status.symbolName)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 44, height: 44)

                // Bold title + secondary subtitle
                VStack(alignment: .leading, spacing: 2) {
                    Text(status.title)
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(1)

                    Text(status.subtitle)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: Theme.Spacing.xs)

                // Crisp Apple-style circular radio indicator
                ZStack {
                    Circle()
                        .strokeBorder(
                            isSelected ? theme.textPrimary : theme.border,
                            lineWidth: isSelected ? 2.5 : 1.5
                        )
                        .frame(width: 24, height: 24)

                    if isSelected {
                        Circle()
                            .fill(theme.textPrimary)
                            .frame(width: 12, height: 12)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.trailing, Theme.Spacing.xxs)
            }
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                // Sombra só no fundo: aplicada ao container ela também borrava texto e ícones.
                Capsule()
                    .fill(theme.surface)
                    .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
            }
            .overlay(
                Capsule()
                    .strokeBorder(
                        isSelected ? tint.opacity(0.55) : theme.border,
                        lineWidth: isSelected ? 1.5 : Theme.Sizes.borderWidth
                    )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(status.title): \(status.subtitle)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Bottom Duration Pill ("Manter status" ↔ "Até alterar")

    private var keepStatusPillBar: some View {
        let shadow = theme.cardShadow

        return Menu {
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.85)) {
                    selectedDuration = .untilChanged
                    isCustomDatePickerExpanded = false
                }
            } label: {
                Label("Até alterar", systemImage: selectedDuration == .untilChanged ? "checkmark" : "infinity")
            }

            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.85)) {
                    selectedDuration = .todayOnly
                    isCustomDatePickerExpanded = false
                }
            } label: {
                Label("Apenas hoje", systemImage: selectedDuration == .todayOnly ? "checkmark" : "sun.max")
            }

            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.85)) {
                    selectedDuration = .untilDate(customDate)
                    isCustomDatePickerExpanded = true
                }
            } label: {
                Label("Escolher data…", systemImage: isUntilDateSelected ? "checkmark" : "calendar")
            }
        } label: {
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: "clock")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(theme.textSecondary)

                Text("Manter status")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                HStack(spacing: Theme.Spacing.xxs) {
                    Text(selectedDuration.displayLabel)
                        .font(Theme.Typography.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(theme.textSecondary)
                }
            }
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background {
                Capsule()
                    .fill(theme.surface)
                    .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
            }
            .overlay(
                Capsule()
                    .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
            )
        }
        .accessibilityLabel("Manter status: \(selectedDuration.displayLabel)")
    }

    private var customDatePickerCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack {
                Text("Manter até")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)
                Spacer()
                Button("OK") {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.85)) {
                        selectedDuration = .untilDate(customDate)
                        isCustomDatePickerExpanded = false
                    }
                }
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.accent)
            }

            DatePicker(
                "Manter status até",
                selection: $customDate,
                in: Calendar.current.startOfDay(for: Date())...,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .tint(theme.accent)
            .onChange(of: customDate) { _, newValue in
                selectedDuration = .untilDate(newValue)
            }
        }
        .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
    }

    private var isUntilDateSelected: Bool {
        if case .untilDate = selectedDuration { return true }
        return false
    }

    private func saveAndDismiss() {
        let finalDuration: ActivityStatusDuration
        if selectedStatus == .active {
            finalDuration = .untilChanged
        } else {
            finalDuration = selectedDuration
        }
        appState.updateActivityStatus(selectedStatus, duration: finalDuration)
        appState.playEightBitSound(.confirm)
        dismiss()
    }
}
