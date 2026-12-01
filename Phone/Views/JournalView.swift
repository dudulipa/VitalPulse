import SwiftUI
import UniformTypeIdentifiers

struct JournalView: View {
    let appState: AppState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var noteDraft: String = ""
    @State private var isExportingJSON: Bool = false
    @State private var exportDocument = JournalJSONDocument()
    @State private var isImportingJSON: Bool = false
    @State private var pendingImportData: Data?
    @State private var showImportStrategyDialog: Bool = false
    @State private var backupFeedbackMessage: String?
    @State private var backupFeedbackIsError: Bool = false

    private var goalGridColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.sm)]
        }
        return [
            GridItem(.flexible(), spacing: Theme.Spacing.sm),
            GridItem(.flexible(), spacing: Theme.Spacing.sm)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            headerSection

            if appState.rawMetrics == nil && appState.isLoadingRawMetrics {
                LoadingStateView(
                    message: "Carregando metas do dia \(appState.formattedSelectedDate)...",
                    cardCount: 2
                )
            } else {
                goalsGridSection
            }

            quickCheckInSection
            dailyNoteSection
            backupFooterSection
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
            Text(appState.formattedSelectedDate)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
    }

    // MARK: - 1. Metas do Dia (Grid 2×2 com Anéis Circulares)

    private var goalsGridSection: some View {
        let goals = appState.userGoals
        let raw = appState.rawMetrics
        let sleepMinutes = raw?.sleepSummary.totalAsleepMinutes ?? 0
        let steps = raw?.steps ?? 0
        let activeKcal = Int((raw?.activeEnergyKcal ?? 0).rounded())
        let dayWorkouts = raw?.workouts ?? []
        let workoutMinutes = Int((dayWorkouts.reduce(0.0) { $0 + $1.durationSeconds } / 60.0).rounded())

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Metas do Dia")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Button {
                    appState.isProfileSheetPresented = true
                } label: {
                    Text("Editar")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.accent)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, Theme.Spacing.xxs)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Editar metas diárias")
            }

            LazyVGrid(columns: goalGridColumns, spacing: Theme.Spacing.sm) {
                goalRingCard(
                    title: "Sono",
                    icon: "bed.double.fill",
                    currentValue: DurationFormatter.formatHoursMinutes(totalMinutes: sleepMinutes),
                    targetText: "Meta \(goals.formattedSleepTarget)",
                    progress: Double(sleepMinutes) / Double(max(1, goals.sleepTargetMinutes)),
                    achieved: sleepMinutes >= goals.sleepTargetMinutes,
                    ringTint: Theme.Colors.accent,
                    historyMetric: .sleepDuration,
                    inputs: appState.computedSummary?.sleepScore.inputsBreakdown ?? []
                )

                goalRingCard(
                    title: "Passos",
                    icon: "figure.walk",
                    currentValue: Self.formatInt(steps),
                    targetText: "Meta \(Self.formatInt(goals.stepsTarget))",
                    progress: Double(steps) / Double(max(1, goals.stepsTarget)),
                    achieved: steps >= goals.stepsTarget,
                    ringTint: Theme.Colors.stressCalm,
                    historyMetric: .steps,
                    inputs: []
                )

                goalRingCard(
                    title: "Calorias",
                    icon: "flame.fill",
                    currentValue: "\(Self.formatInt(activeKcal)) kcal",
                    targetText: "Meta \(Self.formatInt(goals.activeEnergyTargetKcal)) kcal",
                    progress: Double(activeKcal) / Double(max(1, goals.activeEnergyTargetKcal)),
                    achieved: activeKcal >= goals.activeEnergyTargetKcal,
                    ringTint: Theme.Colors.statusHigh,
                    historyMetric: .activeEnergy,
                    inputs: []
                )

                goalRingCard(
                    title: "Treino",
                    icon: "figure.run",
                    currentValue: dayWorkouts.isEmpty
                        ? DurationFormatter.formatHoursMinutes(totalMinutes: 0)
                        : DurationFormatter.formatHoursMinutes(totalMinutes: workoutMinutes),
                    targetText: dayWorkouts.isEmpty
                        ? "Sem treino hoje"
                        : "\(dayWorkouts.count) \(dayWorkouts.count == 1 ? "sessão" : "sessões")",
                    progress: dayWorkouts.isEmpty ? 0.0 : 1.0,
                    achieved: !dayWorkouts.isEmpty,
                    ringTint: Theme.Colors.statusGood,
                    historyMetric: .workoutDuration,
                    inputs: []
                )
            }
        }
    }

    private func goalRingCard(
        title: String,
        icon: String,
        currentValue: String,
        targetText: String,
        progress: Double,
        achieved: Bool,
        ringTint: Color,
        historyMetric: HistoryMetricKind,
        inputs: [MetricInputItem]
    ) -> some View {
        let clamped = min(max(progress, 0.0), 1.0)
        let activeColor = achieved ? Theme.Colors.statusGood : ringTint

        return Button {
            appState.openHistory(for: historyMetric, inputs: inputs)
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                    ZStack {
                        Circle()
                            .stroke(Theme.Colors.ringTrack, lineWidth: Theme.Sizes.goalRingLineWidth)

                        Circle()
                            .trim(from: 0, to: clamped)
                            .stroke(
                                activeColor,
                                style: StrokeStyle(
                                    lineWidth: Theme.Sizes.goalRingLineWidth,
                                    lineCap: .round
                                )
                            )
                            .rotationEffect(.degrees(Theme.Sizes.ringStartAngleDegrees))
                            .animation(
                                reduceMotion
                                    ? nil
                                    : .spring(
                                        response: Theme.Sizes.ringSpringResponse,
                                        dampingFraction: Theme.Sizes.ringSpringDamping
                                    ),
                                value: clamped
                            )

                        VitalSymbol(icon)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(activeColor)
                    }
                    .frame(
                        width: Theme.Sizes.goalRingDiameter,
                        height: Theme.Sizes.goalRingDiameter
                    )

                    Spacer(minLength: 0)

                    if achieved {
                        VitalSymbol("checkmark.circle.fill")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.statusGood)
                    }
                }

                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(title)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)

                    Text(currentValue)
                        .font(Theme.Typography.metricValue)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                    Text(targetText)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(achieved ? Theme.Colors.statusGood : Theme.Colors.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
            }
            .frame(minHeight: Theme.Sizes.goalCardMinHeight, maxHeight: .infinity, alignment: .topLeading)
            .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.card)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Meta de \(title)")
        .accessibilityValue("\(currentValue), \(targetText), \(achieved ? "meta atingida" : "em andamento")")
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }

    // MARK: - 2. Check-in Rápido (Pílulas Fluidas com FlowLayout)

    private var quickCheckInSection: some View {
        let selectedSet = Set(appState.currentJournalEntry.selectedTagIDs)

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Check-in Rápido")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                if !selectedSet.isEmpty {
                    Text("\(selectedSet.count) \(selectedSet.count == 1 ? "ativa" : "ativas")")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .monospacedDigit()
                }
            }

            FlowLayout(
                horizontalSpacing: Theme.Spacing.xs,
                verticalSpacing: Theme.Spacing.xs
            ) {
                ForEach(HabitTagDefinition.defaultCatalog) { tag in
                    let isSelected = selectedSet.contains(tag.id)
                    pillTagChip(tag, isSelected: isSelected)
                        .contextMenu {
                            Button {
                                appState.openHistory(for: .habitTag(id: tag.id, title: tag.title))
                            } label: {
                                Label("Ver histórico (7/30/90d)", vitalSymbol: "chart.xyaxis.line")
                            }
                        }
                }
            }
        }
    }

    private func pillTagChip(_ tag: HabitTagDefinition, isSelected: Bool) -> some View {
        let selectedFg: Color
        let selectedBg: Color
        let selectedBorder: Color
        switch tag.category {
        case .positivo:
            selectedFg = Theme.Colors.liveBadgeForeground
            selectedBg = Theme.Colors.liveBadgeBackground
            selectedBorder = Theme.Colors.statusGood
        case .atencao:
            selectedFg = Theme.Colors.warningForeground
            selectedBg = Theme.Colors.warningSoft
            selectedBorder = Theme.Colors.statusHigh
        case .neutro:
            selectedFg = Theme.Colors.accent
            selectedBg = Theme.Colors.accentSoft
            selectedBorder = Theme.Colors.accent
        }

        return Button {
            appState.toggleJournalTag(tag.id)
        } label: {
            HStack(spacing: Theme.Spacing.xs) {
                VitalSymbol(tag.symbolName)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(isSelected ? selectedFg : Theme.Colors.textSecondary)

                Text(tag.title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(isSelected ? selectedFg : Theme.Colors.textPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, Theme.Sizes.chipHorizontalPadding)
            .padding(.vertical, Theme.Sizes.chipVerticalPadding)
            .background(isSelected ? selectedBg : Theme.Colors.chipInactiveBackground)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(
                        isSelected ? selectedBorder : Theme.Colors.chipInactiveBorder,
                        lineWidth: Theme.Sizes.borderWidth
                    )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tag.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint("Toque para alternar ou pressione e segure para ver histórico de 7, 30 e 90 dias")
    }

    // MARK: - 3. Nota do Dia

    private var dailyNoteSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Nota do Dia")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Text("Auto-salvo")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            TextField(
                "Como você se sentiu hoje?",
                text: $noteDraft,
                axis: .vertical
            )
            .font(Theme.Typography.body)
            .foregroundStyle(Theme.Colors.textPrimary)
            .lineLimit(3...6)
            .padding(Theme.Spacing.md)
            .frame(minHeight: Theme.Sizes.noteMinHeight, alignment: .topLeading)
            .background(Theme.Colors.noteFieldBackground)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.note, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.note, style: .continuous)
                    .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
            )
            .onChange(of: noteDraft) { _, newValue in
                appState.updateJournalNote(newValue)
            }
        }
    }

    // MARK: - 4. Atalho Discreto de Backup JSON

    private var backupFooterSection: some View {
        VStack(alignment: .center, spacing: Theme.Spacing.xs) {
            if let msg = backupFeedbackMessage {
                Text(msg)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(
                        backupFeedbackIsError ? Theme.Colors.errorForeground : Theme.Colors.liveBadgeForeground
                    )
                    .padding(.horizontal, Theme.Spacing.sm)
                    .padding(.vertical, Theme.Spacing.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        backupFeedbackIsError ? Theme.Colors.errorSoft : Theme.Colors.liveBadgeBackground
                    )
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
            }

            Menu {
                Button {
                    prepareExport()
                } label: {
                    Label("Exportar backup JSON", vitalSymbol: "square.and.arrow.up")
                }

                Button {
                    isImportingJSON = true
                } label: {
                    Label("Importar backup JSON", vitalSymbol: "square.and.arrow.down")
                }
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    VitalSymbol("externaldrive.badge.checkmark")
                        .font(Theme.Typography.caption)
                    Text("Exportar ou importar backup JSON")
                        .font(Theme.Typography.caption)
                }
                .foregroundStyle(Theme.Colors.textSecondary)
                .padding(.vertical, Theme.Spacing.xs)
                .padding(.horizontal, Theme.Spacing.sm)
                .contentShape(Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .accessibilityLabel("Exportar ou importar backup JSON do Journal")
        }
        .padding(.top, Theme.Spacing.xs)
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
}
