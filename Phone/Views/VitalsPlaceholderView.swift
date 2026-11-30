import SwiftUI

struct VitalsPlaceholderView: View {
    let appState: AppState

    private struct VitalSlot: Identifiable {
        let id: String
        let title: String
        let unit: String
        let icon: String
        let mockValue: String
        let accent: Color
        let phaseTag: String
    }

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minGridColumnWidth), spacing: Theme.Spacing.sm)]
    }

    private var vitalSlots: [VitalSlot] {
        [
            VitalSlot(
                id: "hrv",
                title: "HRV",
                unit: "ms",
                icon: "waveform.path.ecg",
                mockValue: "64",
                accent: Theme.Colors.batteryHigh,
                phaseTag: "Fase A2"
            ),
            VitalSlot(
                id: "rhr",
                title: "FC Repouso",
                unit: "bpm",
                icon: "heart.fill",
                mockValue: "54",
                accent: Theme.Colors.batteryLow,
                phaseTag: "Fase A2"
            ),
            VitalSlot(
                id: "sleep",
                title: "Sono",
                unit: "h",
                icon: "bed.double.fill",
                mockValue: "7h 35m",
                accent: Theme.Colors.accent,
                phaseTag: "Fase A2"
            ),
            VitalSlot(
                id: "spo2",
                title: "Oxigênio",
                unit: "%",
                icon: "lungs.fill",
                mockValue: "98",
                accent: Theme.Colors.stressCalm,
                phaseTag: "Fase A2"
            ),
            VitalSlot(
                id: "resp",
                title: "Respiração",
                unit: "rpm",
                icon: "wind",
                mockValue: "14,2",
                accent: Theme.Colors.batteryMedium,
                phaseTag: "Fase A2"
            ),
            VitalSlot(
                id: "energy",
                title: "Energia Ativa",
                unit: "kcal",
                icon: "flame.fill",
                mockValue: "485",
                accent: Theme.Colors.stressModerate,
                phaseTag: "Fase A2"
            )
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            sectionHeader
            todayStepsCard
            vitalsGridSection
        }
    }

    private var sectionHeader: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text("Vitals")
                .font(Theme.Typography.largeTitle)
                .foregroundStyle(Theme.Colors.textPrimary)
            Text("Resumo biométrico • \(appState.formattedSelectedDate)")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
    }

    private var todayStepsCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Label("Passos de Hoje", systemImage: "figure.walk")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Text(appState.modeLabel)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(
                        appState.isMockMode
                            ? Theme.Colors.mockBadgeForeground
                            : Theme.Colors.liveBadgeForeground
                    )
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(
                        appState.isMockMode
                            ? Theme.Colors.mockBadgeBackground
                            : Theme.Colors.liveBadgeBackground
                    )
                    .clipShape(Capsule())
            }

            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                if let stepsResult = appState.stepsResult {
                    Text(stepsResult.steps, format: .number)
                        .font(Theme.Typography.metricHero)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                    Text("passos")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textSecondary)
                } else {
                    Text("--")
                        .font(Theme.Typography.metricHero)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                Spacer(minLength: Theme.Spacing.xs)

                Button {
                    Task {
                        await appState.fetchTodaySteps()
                    }
                } label: {
                    HStack(spacing: Theme.Spacing.xxs) {
                        if appState.isBusy {
                            ProgressView()
                                .tint(Theme.Colors.accent)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text("Ler")
                    }
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.accent)
                    .padding(.horizontal, Theme.Spacing.sm)
                    .padding(.vertical, Theme.Spacing.xs)
                    .background(Theme.Colors.accentSoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(appState.isBusy)
            }

            Text(
                appState.stepsResult?.sourceLabel
                    ?? "Toque em Ler ou abra Perfil → Diagnóstico para autorizar o Saúde."
            )
            .font(Theme.Typography.caption)
            .foregroundStyle(Theme.Colors.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .vitalCard()
    }

    private var vitalsGridSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Text("Métricas Vitais (Grade 2×3)")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text("Prévia A1")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            LazyVGrid(columns: gridColumns, spacing: Theme.Spacing.sm) {
                ForEach(vitalSlots) { slot in
                    vitalTile(slot)
                }
            }
        }
    }

    private func vitalTile(_ slot: VitalSlot) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: slot.icon)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(slot.accent)

                Text(slot.title)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                Spacer(minLength: Theme.Spacing.xxs)
            }

            Spacer(minLength: Theme.Spacing.xxs)

            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xxs) {
                Text(appState.isMockMode ? slot.mockValue : "--")
                    .font(Theme.Typography.metricValue)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                if slot.id != "sleep" {
                    Text(slot.unit)
                        .font(Theme.Typography.metricUnit)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }

            Text(slot.phaseTag)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .frame(minHeight: Theme.Sizes.vitalCardMinHeight, alignment: .topLeading)
        .vitalCard(padding: Theme.Spacing.sm)
    }
}
