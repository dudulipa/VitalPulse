import SwiftUI
import UniformTypeIdentifiers

struct JournalView: View {
    let appState: AppState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var noteDraft: String = ""
    @State private var isExportingJSON: Bool = false
    @State private var exportDocument = JournalJSONDocument()
    @State private var isImportingJSON: Bool = false
    @State private var pendingImportData: Data?
    @State private var showImportStrategyDialog: Bool = false
    @State private var backupFeedbackMessage: String?
    @State private var backupFeedbackIsError: Bool = false

    private var tagColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.xs)]
        }
        return [GridItem(.adaptive(minimum: Theme.Sizes.minGridColumnWidth), spacing: Theme.Spacing.xs)]
    }

    private var actionColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.sm)]
        }
        return [GridItem(.adaptive(minimum: Theme.Sizes.minGridColumnWidth), spacing: Theme.Spacing.sm)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            headerSection
            if appState.rawMetrics == nil && appState.isLoadingRawMetrics {
                LoadingStateView(
                    message: "Carregando metas do dia \(appState.formattedSelectedDate)...",
                    cardCount: 1
                )
            } else {
                automaticGoalsCard
            }
            habitTagsCard
            dailyNoteCard
            backupCard
        }
        .sensoryFeedback(.selection, trigger: appState.journalRevision)
        .onAppear {
            noteDraft = appState.currentJournalEntry.note
        }
        .onChange(of: appState.selectedDayKey) { _, _ in
            noteDraft = appState.currentJournalEntry.note
        }
        .onChange(of: appState.journalRevision) { _, _ in
            let stored = appState.currentJournalEntry.note
            if noteDraft != stored {
                noteDraft = stored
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
                backupFeedbackIsError = false
                backupFeedbackMessage = "Backup JSON exportado com sucesso."
            case .failure(let error):
                backupFeedbackIsError = true
                backupFeedbackMessage = "Falha ao exportar: \(error.localizedDescription)"
            }
        }
        .fileImporter(
            isPresented: $isImportingJSON,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleFileImportSelection(result)
        }
        .confirmationDialog(
            "Como deseja importar este backup?",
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
            Text("Mesclar mantém suas anotações locais e atualiza pelos registros mais recentes. Substituir apaga e recria tudo a partir do arquivo.")
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text("Journal")
                .font(Theme.Typography.largeTitle)
                .foregroundStyle(Theme.Colors.textPrimary)
            Text("Metas diárias e check-in manual • \(appState.formattedSelectedDate)")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
    }

    // MARK: - 1. Metas Automáticas do Dia

    private var automaticGoalsCard: some View {
        let goals = appState.userGoals
        let raw = appState.rawMetrics
        let sleepMinutes = raw?.sleepSummary.totalAsleepMinutes ?? 0
        let steps = raw?.steps ?? 0
        let activeKcal = Int((raw?.activeEnergyKcal ?? 0).rounded())
        let dayWorkouts = raw?.workouts ?? []
        let workoutMinutes = Int((dayWorkouts.reduce(0.0) { $0 + $1.durationSeconds } / 60.0).rounded())

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Metas Automáticas do Dia")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Button {
                    appState.isProfileSheetPresented = true
                } label: {
                    Text("Editar Metas")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.accent)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, Theme.Spacing.xxs)
                        .background(Theme.Colors.accentSoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            goalProgressRow(
                title: "Sono",
                icon: "bed.double.fill",
                valueText: "\(RawSleepSummary.formatDuration(minutes: sleepMinutes)) / \(goals.formattedSleepTarget)",
                progress: Double(sleepMinutes) / Double(max(1, goals.sleepTargetMinutes)),
                achieved: sleepMinutes >= goals.sleepTargetMinutes,
                historyMetric: .sleepDuration,
                inputs: appState.computedSummary?.sleepScore.inputsBreakdown ?? []
            )

            goalProgressRow(
                title: "Passos",
                icon: "figure.walk",
                valueText: "\(Self.formatInt(steps)) / \(Self.formatInt(goals.stepsTarget))",
                progress: Double(steps) / Double(max(1, goals.stepsTarget)),
                achieved: steps >= goals.stepsTarget,
                historyMetric: .steps,
                inputs: []
            )

            goalProgressRow(
                title: "Calorias Ativas",
                icon: "flame.fill",
                valueText: "\(Self.formatInt(activeKcal)) / \(Self.formatInt(goals.activeEnergyTargetKcal)) kcal",
                progress: Double(activeKcal) / Double(max(1, goals.activeEnergyTargetKcal)),
                achieved: activeKcal >= goals.activeEnergyTargetKcal,
                historyMetric: .activeEnergy,
                inputs: []
            )

            goalProgressRow(
                title: "Treino no Dia",
                icon: "figure.run",
                valueText: dayWorkouts.isEmpty
                    ? "Nenhum treino registrado"
                    : "\(dayWorkouts.count) treino(s) • \(RawSleepSummary.formatDuration(minutes: workoutMinutes))",
                progress: dayWorkouts.isEmpty ? 0.0 : 1.0,
                achieved: !dayWorkouts.isEmpty,
                historyMetric: .workoutDuration,
                inputs: []
            )
        }
        .vitalCard()
    }

    private func goalProgressRow(
        title: String,
        icon: String,
        valueText: String,
        progress: Double,
        achieved: Bool,
        historyMetric: HistoryMetricKind,
        inputs: [MetricInputItem]
    ) -> some View {
        let clamped = min(max(progress, 0.0), 1.0)
        return Button {
            appState.openHistory(for: historyMetric, inputs: inputs)
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                HStack(spacing: Theme.Spacing.xs) {
                    Image(systemName: icon)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(achieved ? Theme.Colors.batteryHigh : Theme.Colors.accent)

                    Text(title)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)

                    Spacer(minLength: Theme.Spacing.xs)

                    Text(valueText)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                    Image(systemName: achieved ? "checkmark.circle.fill" : "circle")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(achieved ? Theme.Colors.batteryHigh : Theme.Colors.border)

                    Image(systemName: "chart.xyaxis.line")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Theme.Colors.ringTrack)
                        Capsule()
                            .fill(achieved ? Theme.Colors.batteryHigh : Theme.Colors.accent)
                            .frame(width: geo.size.width * clamped)
                    }
                }
                .frame(height: Theme.Sizes.progressBarHeight)
            }
            .padding(Theme.Spacing.sm)
            .background(Theme.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Meta de \(title)")
        .accessibilityValue("\(valueText), \(achieved ? "meta atingida" : "em andamento")")
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }

    // MARK: - 2. Check-in Rápido (Tags Manuais)

    private var habitTagsCard: some View {
        let selectedSet = Set(appState.currentJournalEntry.selectedTagIDs)

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Text("Check-in Rápido")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text("\(selectedSet.count) marcada(s)")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            Text("Toque para registrar hábitos e sintomas em \(appState.formattedSelectedDate).")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            LazyVGrid(columns: tagColumns, spacing: Theme.Spacing.xs) {
                ForEach(HabitTagDefinition.defaultCatalog) { tag in
                    let isSelected = selectedSet.contains(tag.id)
                    tagChip(tag, isSelected: isSelected)
                        .contextMenu {
                            Button {
                                appState.openHistory(for: .habitTag(id: tag.id, title: tag.title))
                            } label: {
                                Label("Ver histórico 7/30/90d", systemImage: "chart.xyaxis.line")
                            }
                        }
                }
            }
        }
        .vitalCard()
    }

    private func tagChip(_ tag: HabitTagDefinition, isSelected: Bool) -> some View {
        let selectedFg: Color
        let selectedBg: Color
        let selectedBorder: Color
        switch tag.category {
        case .positivo:
            selectedFg = Theme.Colors.liveBadgeForeground
            selectedBg = Theme.Colors.liveBadgeBackground
            selectedBorder = Theme.Colors.batteryHigh
        case .atencao:
            selectedFg = Theme.Colors.warningForeground
            selectedBg = Theme.Colors.warningSoft
            selectedBorder = Theme.Colors.batteryMedium
        case .neutro:
            selectedFg = Theme.Colors.accent
            selectedBg = Theme.Colors.accentSoft
            selectedBorder = Theme.Colors.accent
        }

        return HStack(spacing: Theme.Spacing.xxs) {
            Button {
                appState.toggleJournalTag(tag.id)
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    Image(systemName: tag.symbolName)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(isSelected ? selectedFg : Theme.Colors.textSecondary)

                    Text(tag.title)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(isSelected ? selectedFg : Theme.Colors.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                    Spacer(minLength: 0)

                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(selectedFg)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: Theme.Sizes.buttonMinHeight, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            Button {
                appState.openHistory(for: .habitTag(id: tag.id, title: tag.title))
            } label: {
                Image(systemName: "chart.xyaxis.line")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(isSelected ? selectedFg : Theme.Colors.textSecondary)
                    .padding(Theme.Spacing.xxs)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ver histórico de \(tag.title)")
        }
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.vertical, Theme.Spacing.xxs)
        .frame(maxWidth: .infinity, minHeight: Theme.Sizes.buttonMinHeight, alignment: .leading)
        .background(isSelected ? selectedBg : Theme.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                .strokeBorder(
                    isSelected ? selectedBorder : Theme.Colors.border,
                    lineWidth: Theme.Sizes.borderWidth
                )
        )
    }

    // MARK: - 3. Nota do Dia

    private var dailyNoteCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Text("Nota do Dia (Opcional)")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text(appState.selectedDayKey)
                    .font(Theme.Typography.mono)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            TextField(
                "Ex.: Como você se sentiu ao acordar, qualidade do treino, energia...",
                text: $noteDraft,
                axis: .vertical
            )
            .font(Theme.Typography.body)
            .foregroundStyle(Theme.Colors.textPrimary)
            .lineLimit(3...6)
            .padding(Theme.Spacing.sm)
            .frame(minHeight: Theme.Sizes.noteMinHeight, alignment: .topLeading)
            .background(Theme.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                    .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
            )
            .onChange(of: noteDraft) { _, newValue in
                appState.updateJournalNote(newValue)
            }

            HStack {
                Text("Salvamento automático local por data.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Spacer(minLength: Theme.Spacing.xs)
                Button {
                    appState.updateJournalNote(noteDraft)
                } label: {
                    Text("Salvar Nota")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.accent)
                }
                .buttonStyle(.plain)
            }
        }
        .vitalCard()
    }

    // MARK: - 4. Backup do Journal (JSON)

    private var backupCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Backup do Journal (JSON)")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            if let modified = appState.journalLastModifiedAt {
                Text("Última modificação: \(Self.formatDateTime(modified))")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            } else {
                Text("Exporte suas metas e tags em JSON antes de reinstalar ou trocar de iPhone.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            LazyVGrid(columns: actionColumns, spacing: Theme.Spacing.sm) {
                Button {
                    prepareExport()
                } label: {
                    HStack(spacing: Theme.Spacing.xs) {
                        Image(systemName: "square.and.arrow.up")
                        Text("Exportar Journal (JSON)")
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    }
                    .font(Theme.Typography.captionBold)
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
                        Text("Importar JSON")
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    }
                    .font(Theme.Typography.captionBold)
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
            }

            if let msg = backupFeedbackMessage {
                Text(msg)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(
                        backupFeedbackIsError ? Theme.Colors.errorForeground : Theme.Colors.liveBadgeForeground
                    )
                    .padding(Theme.Spacing.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        backupFeedbackIsError ? Theme.Colors.errorSoft : Theme.Colors.liveBadgeBackground
                    )
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
            }
        }
        .vitalCard()
    }

    // MARK: - Backup Helpers

    private func prepareExport() {
        do {
            let data = try appState.exportJournalJSONData()
            exportDocument = JournalJSONDocument(data: data)
            isExportingJSON = true
        } catch {
            backupFeedbackIsError = true
            backupFeedbackMessage = "Erro ao preparar JSON: \(error.localizedDescription)"
        }
    }

    private func handleFileImportSelection(_ result: Result<[URL], Error>) {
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
                backupFeedbackIsError = true
                backupFeedbackMessage = "Não foi possível ler o arquivo: \(error.localizedDescription)"
            }
        case .failure(let error):
            backupFeedbackIsError = true
            backupFeedbackMessage = "Importação cancelada ou falhou: \(error.localizedDescription)"
        }
    }

    private func performImport(strategy: JournalImportStrategy) {
        guard let data = pendingImportData else { return }
        pendingImportData = nil
        do {
            let report = try appState.importJournalJSONData(data, strategy: strategy)
            backupFeedbackIsError = false
            let verb = strategy == .merge ? "mesclado(s)" : "restaurado(s)"
            backupFeedbackMessage = "Backup importado: \(report.importedEntriesCount) dia(s) \(verb) (total: \(report.totalEntriesAfterImport))."
            noteDraft = appState.currentJournalEntry.note
        } catch {
            backupFeedbackIsError = true
            backupFeedbackMessage = error.localizedDescription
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

    private static func formatDateTime(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .numeric, time: .shortened))
    }
}
