import SwiftUI

struct JournalPlaceholderView: View {
    let appState: AppState

    private struct GoalItem: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let icon: String
        let progressText: String
    }

    private var goals: [GoalItem] {
        [
            GoalItem(
                id: "steps",
                title: "Meta de Passos",
                subtitle: "Alvo diário de movimento",
                icon: "figure.walk",
                progressText: appState.isMockMode ? "6.420 / 8.000" : "-- / --"
            ),
            GoalItem(
                id: "sleep",
                title: "Meta de Sono",
                subtitle: "Consistência de recuperação",
                icon: "moon.stars.fill",
                progressText: appState.isMockMode ? "7h 35m / 8h" : "-- / --"
            ),
            GoalItem(
                id: "hydration",
                title: "Hidratação",
                subtitle: "Registro manual rápido",
                icon: "drop.fill",
                progressText: appState.isMockMode ? "2,1 / 2,5 L" : "-- / --"
            )
        ]
    }

    private var sampleTags: [String] {
        ["Cafeína", "Treino intenso", "Leitura noturna", "Álcool", "Estresse alto", "Alongamento"]
    }

    private var tagColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minGridColumnWidth), spacing: Theme.Spacing.xs)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Journal")
                    .font(Theme.Typography.largeTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text("Metas diárias e hábitos manuais • Fase A4")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                Text("Metas do Dia")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)

                ForEach(goals) { goal in
                    HStack(spacing: Theme.Spacing.sm) {
                        Image(systemName: goal.icon)
                            .font(Theme.Typography.headline)
                            .foregroundStyle(Theme.Colors.accent)
                            .frame(
                                width: Theme.Sizes.iconButtonDiameter,
                                height: Theme.Sizes.iconButtonDiameter
                            )
                            .background(Theme.Colors.accentSoft)
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Text(goal.title)
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Text(goal.subtitle)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }

                        Spacer(minLength: Theme.Spacing.xs)

                        Text(goal.progressText)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    }
                    .padding(Theme.Spacing.sm)
                    .background(Theme.Colors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                }
            }
            .vitalCard()

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack {
                    Text("Tags Manuais")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("Fase A4")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                Text("Registre fatores diários para correlacionar com sono, HRV e Bateria Corporal.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                LazyVGrid(columns: tagColumns, spacing: Theme.Spacing.xs) {
                    ForEach(sampleTags, id: \.self) { tag in
                        HStack(spacing: Theme.Spacing.xs) {
                            Circle()
                                .fill(Theme.Colors.accent)
                                .frame(width: Theme.Sizes.accentDotSize, height: Theme.Sizes.accentDotSize)
                            Text(tag)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, Theme.Spacing.xs)
                        .background(Theme.Colors.surfaceElevated)
                        .clipShape(Capsule())
                    }
                }
            }
            .vitalCard()
        }
    }
}
