import SwiftUI

struct ProfileSheetView: View {
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    profileGoalsPlaceholderCard
                    modeSwitchCard
                    DiagnosticView(appState: appState)
                }
                .padding(Theme.Spacing.md)
            }
            .background(Theme.Colors.background)
            .navigationTitle("Perfil e Diagnóstico")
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
    }

    private var profileGoalsPlaceholderCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: "person.crop.circle.fill")
                    .font(Theme.Typography.largeTitle)
                    .foregroundStyle(Theme.Colors.accent)

                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Perfil & Metas")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text("Configuração de metas pessoais, zonas cardíacas e sono (Fase A4).")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .vitalCard()
    }

    private var modeSwitchCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Fonte de Dados")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text("Modo atual: \(appState.modeLabel)")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                Spacer(minLength: Theme.Spacing.xs)

                Button {
                    appState.toggleMode()
                } label: {
                    Text("Alternar Real / Mock")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.onAccent)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, Theme.Spacing.xs)
                        .background(Theme.Colors.accent)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(appState.isBusy)
            }
        }
        .vitalCard()
    }
}
