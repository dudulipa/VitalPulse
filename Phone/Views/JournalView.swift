import SwiftUI
import UniformTypeIdentifiers

struct JournalView: View {
    let appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.vitalTheme) private var theme

    /// Sheet própria: o diário já está dentro da sheet de Perfil, e a da raiz não abre por cima dela.
    @State private var tagHistory: HistoryModalRequest?
    @State private var noteDraft: String = ""
    @State private var isExportingJSON: Bool = false
    @State private var exportDocument = JournalJSONDocument()
    @State private var isImportingJSON: Bool = false
    @State private var pendingImportData: Data?
    @State private var showImportStrategyDialog: Bool = false
    @State private var backupFeedbackMessage: String?
    @State private var backupFeedbackIsError: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            headerSection

            if let error = appState.journalFileError {
                VitalErrorBannerView(title: "Diário com problema", message: error) {
                    Task { await appState.refreshCurrentTab() }
                }
            }

            subjectiveCalibrationSection
            hooperCheckInSection
            quickCheckInSection
            dailyNoteSection
            backupFooterSection
        }
        .sheet(item: $tagHistory) { request in
            MetricHistoryModalView(appState: appState, request: request)
                .vitalAppearance(appState.selectedTheme)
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
            Text("Diário")
                .vitalFont(.screenTitle)
                .foregroundStyle(theme.textPrimary)
            Text(appState.formattedSelectedDate)
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
        }
    }

    // MARK: - 1B. Calibração Subjetiva ("Como me sinto 1–5")

    private var subjectiveCalibrationSection: some View {
        let entry = appState.currentJournalEntry

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Como me sinto (1–5)")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Text("Opcional")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }

            VStack(spacing: 0) {
                feelingScoreRow(
                    title: "Manhã",
                    symbol: "sun.horizon.fill",
                    accent: theme.metricTime,
                    selectedScore: entry.morningFeelingScore,
                    onSelect: { score in
                        appState.updateMorningFeeling(score)
                    }
                )

                VitalHairlineDivider(leadingInset: Theme.Spacing.dividerLeadingInset)

                feelingScoreRow(
                    title: "Noite",
                    symbol: "moon.stars.fill",
                    accent: theme.metricSleep,
                    selectedScore: entry.eveningFeelingScore,
                    onSelect: { score in
                        appState.updateEveningFeeling(score)
                    }
                )
            }
            .vitalGroupedContainer()
        }
    }

    private func feelingScoreRow(
        title: String,
        symbol: String,
        accent: Color,
        selectedScore: Int?,
        onSelect: @escaping (Int) -> Void
    ) -> some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            VitalSymbol(symbol)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(accent)
                .frame(
                    width: Theme.Sizes.goalRowRingDiameter,
                    height: Theme.Sizes.goalRowRingDiameter
                )
                .background(accent.opacity(Theme.Sizes.sportBadgeBackgroundOpacity))
                .clipShape(Circle())

            Text(title)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: Theme.Spacing.xs)

            HStack(spacing: Theme.Spacing.tight) {
                ForEach(1...5, id: \.self) { score in
                    let isSelected = selectedScore == score
                    Button {
                        onSelect(score)
                    } label: {
                        Text("\(score)")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(isSelected ? theme.onAccent : theme.textSecondary)
                            .monospacedDigit()
                            .frame(
                                width: Theme.Sizes.feelingScoreButtonSize,
                                height: Theme.Sizes.feelingScoreButtonSize
                            )
                            .background(
                                isSelected ? accent : theme.surfaceElevated,
                                in: Circle()
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        isSelected ? accent : theme.border,
                                        lineWidth: Theme.Sizes.borderWidth
                                    )
                            )
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(title) nota \(score) de 5")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.cardHorizontal)
        .padding(.vertical, Theme.Spacing.rowVertical)
    }

    // MARK: - 1C. Índice de Hooper (4 itens, escala 1–7)

    private var hooperCheckInSection: some View {
        let hooper = appState.currentJournalEntry.hooperCheckIn ?? HooperCheckIn()

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Índice de Hooper (1–7)")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                if let total = hooper.totalScore {
                    Text("\(total)/28")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.accent)
                        .monospacedDigit()
                        .padding(.horizontal, Theme.Spacing.xs)
                        .padding(.vertical, Theme.Spacing.xxs)
                        .background(theme.accentSoft)
                        .clipShape(theme.pillShape)
                } else {
                    Text("1 ótimo • 7 alto")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                }
            }

            VStack(spacing: 0) {
                hooperItemRow(
                    title: "Fadiga",
                    symbol: "flame.fill",
                    accent: theme.metricFatigue,
                    selectedValue: hooper.fatigue,
                    onSelect: { appState.updateHooperField(fatigue: $0) }
                )

                VitalHairlineDivider(leadingInset: Theme.Spacing.md)

                hooperItemRow(
                    title: "Estresse",
                    symbol: "waveform.path.ecg",
                    accent: theme.metricCalories,
                    selectedValue: hooper.stress,
                    onSelect: { appState.updateHooperField(stress: $0) }
                )

                VitalHairlineDivider(leadingInset: Theme.Spacing.md)

                hooperItemRow(
                    title: "Dor muscular",
                    symbol: "figure.strengthtraining.traditional",
                    accent: theme.sportStrength,
                    selectedValue: hooper.soreness,
                    onSelect: { appState.updateHooperField(soreness: $0) }
                )

                VitalHairlineDivider(leadingInset: Theme.Spacing.md)

                hooperItemRow(
                    title: "Qualidade do sono",
                    symbol: "bed.double.fill",
                    accent: theme.metricSleep,
                    selectedValue: hooper.sleepQuality,
                    onSelect: { appState.updateHooperField(sleepQuality: $0) }
                )
            }
            .vitalGroupedContainer()
        }
    }

    private func hooperItemRow(
        title: String,
        symbol: String,
        accent: Color,
        selectedValue: Int?,
        onSelect: @escaping (Int) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                VitalSymbol(symbol)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(accent)

                Text(title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Text(selectedValue.map { "\($0)/7" } ?? "--")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(selectedValue != nil ? accent : theme.textSecondary)
                    .monospacedDigit()
            }

            HStack(spacing: Theme.Spacing.xxs) {
                ForEach(HooperCheckIn.minValue...HooperCheckIn.maxValue, id: \.self) { value in
                    let isSelected = selectedValue == value
                    Button {
                        onSelect(value)
                    } label: {
                        Text("\(value)")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(isSelected ? theme.onAccent : theme.textSecondary)
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, minHeight: Theme.Sizes.hooperScoreMinHeight)
                            .background(
                                isSelected ? accent : theme.surfaceElevated,
                                in: RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                                    .strokeBorder(
                                        isSelected ? accent : theme.border,
                                        lineWidth: Theme.Sizes.borderWidth
                                    )
                            )
                            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(title) nota \(value) de 7")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.cardHorizontal)
        .padding(.vertical, Theme.Spacing.sm)
    }

    // MARK: - 2. Check-in Rápido (Pílulas Fluidas em FlowLayout)

    private var quickCheckInSection: some View {
        let selectedSet = Set(appState.currentJournalEntry.selectedTagIDs)

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Check-in Rápido")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                if !selectedSet.isEmpty {
                    Text("\(selectedSet.count) \(selectedSet.count == 1 ? "ativa" : "ativas")")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)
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
                                tagHistory = HistoryModalRequest(metric: .habitTag(id: tag.id, title: tag.title))
                            } label: {
                                Label("Ver histórico (7/30/90d)", vitalSymbol: "chart.xyaxis.line")
                            }
                        }
                }
            }
        }
    }

    private func pillTagChip(_ tag: HabitTagDefinition, isSelected: Bool) -> some View {
        let accent: Color = switch tag.category {
        case .positivo: theme.metricHRV
        case .atencao: theme.metricFatigue
        case .neutro: theme.metricDistance
        }
        let selectedBg = accent.opacity(Theme.Sizes.badgeSoftBackgroundOpacity)
        let selectedBorder = accent.opacity(Theme.Sizes.badgeBorderOpacity)

        return Button {
            appState.toggleJournalTag(tag.id)
        } label: {
            HStack(spacing: Theme.Spacing.xs) {
                VitalSymbol(tag.symbolName)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(isSelected ? accent : theme.textSecondary)

                Text(tag.title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(isSelected ? accent : theme.textPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, Theme.Sizes.chipHorizontalPadding)
            .padding(.vertical, Theme.Sizes.chipVerticalPadding)
            .background(isSelected ? selectedBg : theme.chipInactiveBackground)
            .clipShape(theme.pillShape)
            .overlay(
                theme.pillShape
                    .strokeBorder(
                        isSelected ? selectedBorder : theme.chipInactiveBorder,
                        lineWidth: Theme.Sizes.borderWidth
                    )
            )
            .contentShape(theme.pillShape)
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
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Text("Auto-salvo")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }

            TextField(
                "Como você se sentiu hoje?",
                text: $noteDraft,
                axis: .vertical
            )
            .font(Theme.Typography.body)
            .foregroundStyle(theme.textPrimary)
            .lineLimit(3...6)
            .padding(Theme.Spacing.md)
            .frame(minHeight: Theme.Sizes.noteMinHeight, alignment: .topLeading)
            .background(theme.noteFieldBackground)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.note, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.note, style: .continuous)
                    .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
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
                        backupFeedbackIsError ? theme.errorForeground : theme.liveBadgeForeground
                    )
                    .padding(.horizontal, Theme.Spacing.sm)
                    .padding(.vertical, Theme.Spacing.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        backupFeedbackIsError ? theme.errorSoft : theme.liveBadgeBackground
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
                .foregroundStyle(theme.textSecondary)
                .padding(.vertical, Theme.Spacing.xs)
                .padding(.horizontal, Theme.Spacing.sm)
                .contentShape(theme.pillShape)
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

}
