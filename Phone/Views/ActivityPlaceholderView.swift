import SwiftUI

struct ActivityPlaceholderView: View {
    let appState: AppState

    private enum PeriodFilter: String, CaseIterable, Identifiable {
        case week = "7D"
        case month = "30D"
        case quarter = "90D"

        var id: String { rawValue }
    }

    private struct WorkoutPreview: Identifiable {
        let id: String
        let title: String
        let icon: String
        let duration: String
        let energy: String
        let dateLabel: String
    }

    @State private var selectedPeriod: PeriodFilter = .week

    private var workouts: [WorkoutPreview] {
        [
            WorkoutPreview(
                id: "run",
                title: "Corrida ao Ar Livre",
                icon: "figure.run",
                duration: "42 min",
                energy: "410 kcal",
                dateLabel: "Hoje"
            ),
            WorkoutPreview(
                id: "strength",
                title: "Treino de Força",
                icon: "dumbbell.fill",
                duration: "50 min",
                energy: "295 kcal",
                dateLabel: "Ontem"
            ),
            WorkoutPreview(
                id: "walk",
                title: "Caminhada",
                icon: "figure.walk",
                duration: "31 min",
                energy: "145 kcal",
                dateLabel: "2 dias atrás"
            )
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Activity")
                    .font(Theme.Typography.largeTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text("Treinos e carga de exercício • Fase A6")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            periodSelector

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack {
                    Text("Treinos Recentes")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("Fase A6")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                ForEach(workouts) { workout in
                    HStack(spacing: Theme.Spacing.sm) {
                        Image(systemName: workout.icon)
                            .font(Theme.Typography.headline)
                            .foregroundStyle(Theme.Colors.accent)
                            .frame(
                                width: Theme.Sizes.iconButtonDiameter,
                                height: Theme.Sizes.iconButtonDiameter
                            )
                            .background(Theme.Colors.accentSoft)
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Text(workout.title)
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Text(workout.dateLabel)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }

                        Spacer(minLength: Theme.Spacing.xs)

                        VStack(alignment: .trailing, spacing: Theme.Spacing.xxs) {
                            Text(appState.isMockMode ? workout.duration : "--")
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Text(appState.isMockMode ? workout.energy : "-- kcal")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                    }
                    .padding(Theme.Spacing.sm)
                    .background(Theme.Colors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                }
            }
            .vitalCard()
        }
    }

    private var periodSelector: some View {
        HStack(spacing: Theme.Spacing.xs) {
            ForEach(PeriodFilter.allCases) { period in
                let isSelected = period == selectedPeriod
                Button {
                    selectedPeriod = period
                } label: {
                    Text(period.rawValue)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(
                            isSelected ? Theme.Colors.onAccent : Theme.Colors.textSecondary
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.xs)
                        .background(
                            isSelected ? Theme.Colors.accent : Theme.Colors.surface
                        )
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    isSelected ? Theme.Colors.accent : Theme.Colors.border,
                                    lineWidth: Theme.Sizes.borderWidth
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}
