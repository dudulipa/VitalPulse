import SwiftUI
import UniformTypeIdentifiers

struct ProfileSheetView: View {
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var isExportingJSON: Bool = false
    @State private var exportDocument = JournalJSONDocument()
    @State private var isImportingJSON: Bool = false
    @State private var pendingImportData: Data?
    @State private var showImportStrategyDialog: Bool = false
    @State private var backupMessage: String?
    @State private var backupIsError: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    goalsCard
                    backupAndRestoreCard
                    dataModeAndCacheCard
                    auditNavigationCard
                }
                .padding(Theme.Spacing.md)
            }
            .background(Theme.Colors.background)
            .navigationTitle("Perfil, Metas & Backup")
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
            .fileExporter(
                isPresented: $isExportingJSON,
                document: exportDocument,
                contentType: .json,
                defaultFilename: JournalJSONDocument.suggestedFilename()
            ) { result in
                switch result {
                case .success:
                    backupIsError = false
                    backupMessage = "Backup exportado com sucesso."
                case .failure(let error):
                    backupIsError = true
                    backupMessage = "Erro ao exportar: \(error.localizedDescription)"
                }
            }
            .fileImporter(
                isPresented: $isImportingJSON,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleImportSelection(result)
            }
            .confirmationDialog(
                "Estratégia de importação do backup",
                isPresented: $showImportStrategyDialog,
                titleVisibility: .visible
            ) {
                Button("Mesclar com dados atuais") {
                    performImport(strategy: .merge)
                }
                Button("Substituir tudo", role: .destructive) {
                    performImport(strategy: .replace)
                }
                Button("Cancelar", role: .cancel) {
                    pendingImportData = nil
                }
            } message: {
                Text("Escolha se deseja mesclar o arquivo JSON com os dados locais ou substituir todas as entradas e metas.")
            }
        }
    }

    // MARK: - 1. Metas Pessoais

    private var goalsCard: some View {
        let sleepBinding = Binding<Int>(
            get: { appState.userGoals.sleepTargetMinutes },
            set: { newVal in
                var updated = appState.userGoals
                updated.sleepTargetMinutes = newVal
                appState.updateGoals(updated)
            }
        )

        let stepsBinding = Binding<Int>(
            get: { appState.userGoals.stepsTarget },
            set: { newVal in
                var updated = appState.userGoals
                updated.stepsTarget = newVal
                appState.updateGoals(updated)
            }
        )

        let energyBinding = Binding<Int>(
            get: { appState.userGoals.activeEnergyTargetKcal },
            set: { newVal in
                var updated = appState.userGoals
                updated.activeEnergyTargetKcal = newVal
                appState.updateGoals(updated)
            }
        )

        let maxHRBinding = Binding<Int>(
            get: { appState.userGoals.maxHeartRateBpm },
            set: { newVal in
                var updated = appState.userGoals
                updated.maxHeartRateBpm = newVal
                appState.updateGoals(updated)
            }
        )

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Label("Metas Pessoais", systemImage: "target")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            Text("Alterar a meta de sono recalcula imediatamente o Sleep Score e a Bateria Corporal.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Stepper(
                value: sleepBinding,
                in: UserGoals.sleepMinMinutes...UserGoals.sleepMaxMinutes,
                step: UserGoals.sleepStepMinutes
            ) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Meta de Sono")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text(appState.userGoals.formattedSleepTarget)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.accent)
                }
            }
            .padding(Theme.Spacing.sm)
            .background(Theme.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

            Stepper(
                value: stepsBinding,
                in: UserGoals.stepsMin...UserGoals.stepsMax,
                step: UserGoals.stepsStep
            ) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Meta de Passos")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text("\(Self.formatInt(appState.userGoals.stepsTarget)) passos")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.accent)
                }
            }
            .padding(Theme.Spacing.sm)
            .background(Theme.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

            Stepper(
                value: energyBinding,
                in: UserGoals.activeEnergyMinKcal...UserGoals.activeEnergyMaxKcal,
                step: UserGoals.activeEnergyStepKcal
            ) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Meta de Calorias Ativas")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text("\(Self.formatInt(appState.userGoals.activeEnergyTargetKcal)) kcal")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.accent)
                }
            }
            .padding(Theme.Spacing.sm)
            .background(Theme.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

            Stepper(
                value: maxHRBinding,
                in: UserGoals.maxHeartRateMinBpm...UserGoals.maxHeartRateMaxBpm,
                step: UserGoals.maxHeartRateStepBpm
            ) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("FC Máxima (Zonas Z1–Z5)")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text("\(appState.userGoals.maxHeartRateBpm) bpm")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.accent)
                }
            }
            .padding(Theme.Spacing.sm)
            .background(Theme.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
        }
        .vitalCard()
    }

    // MARK: - 2. Backup e Restauração (JSON)

    private var backupAndRestoreCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Label("Backup e Restauração (JSON)", systemImage: "doc.badge.arrow.up.fill")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            Text("Salve suas metas e histórico de Journal em JSON local para restaurar após qualquer reinstalação.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                prepareExport()
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    Image(systemName: "square.and.arrow.up")
                    Text("Exportar Journal e Metas (JSON)")
                    Spacer(minLength: 0)
                }
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.onAccent)
                .frame(maxWidth: .infinity, minHeight: Theme.Sizes.buttonMinHeight)
                .padding(.horizontal, Theme.Spacing.sm)
                .background(Theme.Colors.accent)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                isImportingJSON = true
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    Image(systemName: "square.and.arrow.down")
                    Text("Importar Backup (JSON)")
                    Spacer(minLength: 0)
                }
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .frame(maxWidth: .infinity, minHeight: Theme.Sizes.buttonMinHeight)
                .padding(.horizontal, Theme.Spacing.sm)
                .background(Theme.Colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                        .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
                )
            }
            .buttonStyle(.plain)

            if let msg = backupMessage {
                Text(msg)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(
                        backupIsError ? Theme.Colors.errorForeground : Theme.Colors.liveBadgeForeground
                    )
                    .padding(Theme.Spacing.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        backupIsError ? Theme.Colors.errorSoft : Theme.Colors.liveBadgeBackground
                    )
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
            }
        }
        .vitalCard()
    }

    // MARK: - 3. Modo de Dados & Cache

    private var dataModeAndCacheCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Fonte de Dados & Cache")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            HStack(spacing: Theme.Spacing.xs) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Modo atual")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                    Text(appState.modeLabel)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)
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

            Divider()

            HStack(spacing: Theme.Spacing.xs) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Cache de 30 Dias")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text(cacheSubtitle)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: Theme.Spacing.xs)

                Button {
                    appState.clearAllCache()
                } label: {
                    Text("Limpar Cache")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.errorForeground)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, Theme.Spacing.xs)
                        .background(Theme.Colors.errorSoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .vitalCard()
    }

    private var cacheSubtitle: String {
        if let cleared = appState.lastCacheClearDate {
            let time = cleared.formatted(Date.FormatStyle(date: .omitted, time: .standard))
            return "Limpo às \(time)."
        }
        return "Força recálculo completo dos últimos 30 dias."
    }

    // MARK: - 4. Ferramentas de Auditoria & Diagnóstico

    private var auditNavigationCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Auditoria & Diagnóstico")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            NavigationLink {
                ScrollView {
                    VitalsCalculationsView(appState: appState)
                        .padding(Theme.Spacing.md)
                }
                .background(Theme.Colors.background)
                .navigationTitle("Auditoria de Cálculos (A3)")
                .navigationBarTitleDisplayMode(.inline)
            } label: {
                auditNavRow(
                    title: "Auditoria de Cálculos (Fase A3)",
                    subtitle: "Entradas usadas, fórmulas, Stress 30 min e Baselines",
                    icon: "function"
                )
            }
            .buttonStyle(.plain)

            NavigationLink {
                ScrollView {
                    RawMetricsAuditView(appState: appState)
                        .padding(Theme.Spacing.md)
                }
                .background(Theme.Colors.background)
                .navigationTitle("Dados Brutos (A2)")
                .navigationBarTitleDisplayMode(.inline)
            } label: {
                auditNavRow(
                    title: "Conferência de Brutos (Fase A2)",
                    subtitle: "Leitura direta dos 12 tipos do HealthKit",
                    icon: "list.bullet.clipboard"
                )
            }
            .buttonStyle(.plain)

            NavigationLink {
                ScrollView {
                    DiagnosticView(appState: appState)
                        .padding(Theme.Spacing.md)
                }
                .background(Theme.Colors.background)
                .navigationTitle("Diagnóstico (A0)")
                .navigationBarTitleDisplayMode(.inline)
            } label: {
                auditNavRow(
                    title: "Painel de Diagnóstico (Fase A0)",
                    subtitle: "Permissões, Bundle ID, UserDefaults e erros",
                    icon: "stethoscope"
                )
            }
            .buttonStyle(.plain)
        }
        .vitalCard()
    }

    private func auditNavRow(title: String, subtitle: String, icon: String) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            Image(systemName: icon)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.accent)
                .frame(
                    width: Theme.Sizes.dateNavButtonSize,
                    height: Theme.Sizes.dateNavButtonSize
                )
                .background(Theme.Colors.accentSoft)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(subtitle)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            Spacer(minLength: Theme.Spacing.xs)

            Image(systemName: "chevron.right")
                .font(Theme.Typography.captionBold)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .padding(Theme.Spacing.sm)
        .background(Theme.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    // MARK: - Helpers

    private func prepareExport() {
        do {
            let data = try appState.exportJournalJSONData()
            exportDocument = JournalJSONDocument(data: data)
            isExportingJSON = true
        } catch {
            backupIsError = true
            backupMessage = "Erro ao exportar JSON: \(error.localizedDescription)"
        }
    }

    private func handleImportSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let didStart = url.startAccessingSecurityScopedResource()
            defer {
                if didStart { url.stopAccessingSecurityScopedResource() }
            }
            do {
                pendingImportData = try Data(contentsOf: url)
                showImportStrategyDialog = true
            } catch {
                backupIsError = true
                backupMessage = "Não foi possível ler o arquivo: \(error.localizedDescription)"
            }
        case .failure(let error):
            backupIsError = true
            backupMessage = "Falha na seleção do arquivo: \(error.localizedDescription)"
        }
    }

    private func performImport(strategy: JournalImportStrategy) {
        guard let data = pendingImportData else { return }
        pendingImportData = nil
        do {
            let report = try appState.importJournalJSONData(data, strategy: strategy)
            backupIsError = false
            let verb = strategy == .merge ? "mesclado(s)" : "restaurado(s)"
            backupMessage = "Importação concluída: \(report.importedEntriesCount) dia(s) \(verb) (total: \(report.totalEntriesAfterImport))."
        } catch {
            backupIsError = true
            backupMessage = error.localizedDescription
        }
    }

    private static let intFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f
    }()

    private static func formatInt(_ value: Int) -> String {
        intFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
