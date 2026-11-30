import HealthKit
import SwiftUI

struct DiagnosticView: View {
    let appState: AppState

    private var actionColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minActionColumnWidth), spacing: Theme.Spacing.sm)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            stepsSummaryCard
            actionsGrid
            diagnosticsDetailsCard
        }
    }

    private var stepsSummaryCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                    Text("Passos de Hoje")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textSecondary)
                    Spacer(minLength: Theme.Spacing.xs)
                    modeBadge
                }

                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Passos de Hoje")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textSecondary)
                    modeBadge
                }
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

                if appState.isBusy {
                    ProgressView()
                        .tint(Theme.Colors.accent)
                        .accessibilityLabel("Consultando dados")
                }
            }

            if let stepsResult = appState.stepsResult {
                Text("Fonte: \(stepsResult.sourceLabel)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            } else {
                Text("Toque em \"2. Ler Passos de Hoje\" para executar a consulta.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            Divider()

            Label {
                Text("Compare este número com o app Saúde. Se o Saúde negou a leitura, o iOS devolve 0 sem erro.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(Theme.Colors.batteryMedium)
            }
        }
        .vitalCard()
    }

    private var modeBadge: some View {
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

    private var actionsGrid: some View {
        LazyVGrid(columns: actionColumns, spacing: Theme.Spacing.sm) {
            actionButton(
                title: "1. Pedir Permissão Saúde",
                systemImage: "heart.text.square.fill",
                background: Theme.Colors.batteryLow,
                foreground: Theme.Colors.onAccent,
                disabled: appState.isBusy
            ) {
                Task {
                    await appState.requestAuthorization()
                }
            }

            actionButton(
                title: "2. Ler Passos de Hoje",
                systemImage: "figure.walk",
                background: Theme.Colors.accent,
                foreground: Theme.Colors.onAccent,
                disabled: appState.isBusy
            ) {
                Task {
                    await appState.fetchTodaySteps()
                }
            }

            actionButton(
                title: "Alternar Real / Mock",
                systemImage: "arrow.triangle.2.circlepath",
                background: Theme.Colors.surfaceElevated,
                foreground: Theme.Colors.textPrimary,
                disabled: appState.isBusy
            ) {
                appState.toggleMode()
            }

            actionButton(
                title: "Gravar Teste Local",
                systemImage: "externaldrive.badge.checkmark",
                background: Theme.Colors.surfaceElevated,
                foreground: Theme.Colors.textPrimary,
                disabled: false
            ) {
                appState.recordManualCheck()
            }
        }
    }

    private func actionButton(
        title: String,
        systemImage: String,
        background: Color,
        foreground: Color,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: systemImage)
                Text(title)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .font(Theme.Typography.subheadline)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: Theme.Sizes.buttonMinHeight, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.vertical, Theme.Spacing.xs)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
            .opacity(disabled ? Theme.Sizes.disabledOpacity : 1)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private var diagnosticsDetailsCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Painel de Diagnóstico")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            diagnosticRow(title: "Etapa", value: "Fase A6 (Activity: treinos, mapa GPS, zonas Z1–Z5, baseline e recuperação)")
            diagnosticRow(title: "Bundle ID", value: Bundle.main.bundleIdentifier ?? "Indisponível")
            diagnosticRow(title: "Versão do iOS", value: ProcessInfo.processInfo.operatingSystemVersionString)
            diagnosticRow(
                title: "HKHealthStore.isHealthDataAvailable()",
                value: HKHealthStore.isHealthDataAvailable() ? "true (Disponível)" : "false (Indisponível)"
            )

            Divider()

            Text("requestAuthorization")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textPrimary)

            if let auth = appState.authResult {
                diagnosticRow(title: "Status", value: auth.requestSucceeded ? "Sucesso" : "Falha")
                diagnosticRow(title: "Disponível na chamada", value: auth.isHealthDataAvailable ? "true" : "false")
                diagnosticRow(title: "Horário", value: Self.formatDateTime(auth.timestamp))
                diagnosticRow(title: "Erro / Código", value: auth.errorDescription ?? "Nenhum erro")
            } else {
                Text("Ainda não solicitado nesta sessão.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            Divider()

            Text("fetchTodaySteps")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textPrimary)

            if let steps = appState.stepsResult {
                diagnosticRow(title: "Passos retornados", value: "\(steps.steps)")
                diagnosticRow(
                    title: "Intervalo consultado",
                    value: "\(Self.formatDateTime(steps.startDate)) → \(Self.formatDateTime(steps.endDate))"
                )
                diagnosticRow(title: "Origem", value: steps.sourceLabel)
                diagnosticRow(title: "Erro exato", value: steps.errorDescription ?? "Nenhum erro")
            } else {
                Text("Ainda não consultado nesta sessão.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            Divider()

            Text("Persistência Local (UserDefaults)")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textPrimary)

            diagnosticRow(
                title: "firstLaunchDate",
                value: Self.formatDateTime(appState.persistenceSnapshot.firstLaunchDate)
            )
            diagnosticRow(
                title: "launchCount",
                value: "\(appState.persistenceSnapshot.launchCount)"
            )
            diagnosticRow(
                title: "lastManualCheckDate",
                value: appState.persistenceSnapshot.lastManualCheckDate.map(Self.formatDateTime) ?? "Nunca gravado"
            )

            Divider()

            Label {
                Text("Se o app fechar ao abrir, veja Ajustes > Privacidade e Segurança > Análise e Melhorias > Dados de Análise.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.Colors.batteryMedium)
            }
        }
        .vitalCard()
    }

    private func diagnosticRow(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(title)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text(value)
                .font(Theme.Typography.mono)
                .foregroundStyle(Theme.Colors.textPrimary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private static func formatDateTime(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle(date: .numeric, time: .standard)
        )
    }
}
