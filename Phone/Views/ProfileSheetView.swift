import SwiftUI
import UniformTypeIdentifiers

struct ProfileSheetView: View {
    @Bindable var appState: AppState
    @Bindable var assistant: HealthAssistant
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vitalTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var isExportingJSON: Bool = false
    @State private var exportDocument = JournalJSONDocument()
    @State private var isImportingJSON: Bool = false
    @State private var pendingImportData: Data?
    @State private var showImportStrategyDialog: Bool = false
    @State private var backupMessage: String?
    @State private var backupIsError: Bool = false

    // Estado local da configuração do Assistente IA (chave nunca persiste em UserDefaults)
    @State private var apiKeyDraft: String = ""
    @State private var keyFeedbackMessage: String?
    @State private var keyFeedbackIsError: Bool = false
    @State private var isTestingConnection: Bool = false
    @State private var connectionTestMessage: String?
    @State private var connectionTestSucceeded: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    appearanceCard
                    personalProfileCard
                    goalsCard
                    aiAssistantSettingsCard
                    backupAndRestoreCard
                    dataModeAndCacheCard
                    auditNavigationCard
                    wellnessDisclaimerFooter
                }
                .padding(Theme.Spacing.md)
            }
            .background(theme.background)
            .navigationTitle("Perfil, Metas & Backup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar") {
                        dismiss()
                    }
                    .font(Theme.Typography.subheadline)
                    .vitalGlassButtonStyle()
                }
            }
            .sensoryFeedback(.selection, trigger: appState.selectedTheme)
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
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    // MARK: - 0. Aparência — Galeria de 8 Temas (Clássicos + Signature Skins)

    private var appearanceCard: some View {
        let classicColumns = dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: Theme.Spacing.xs)]
            : [
                GridItem(.flexible(), spacing: Theme.Spacing.xs),
                GridItem(.flexible(), spacing: Theme.Spacing.xs),
                GridItem(.flexible(), spacing: Theme.Spacing.xs)
            ]
        let signatureColumns = dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: Theme.Spacing.xs)]
            : [
                GridItem(.flexible(), spacing: Theme.Spacing.xs),
                GridItem(.flexible(), spacing: Theme.Spacing.xs)
            ]

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Label("Aparência", vitalSymbol: "paintbrush.fill")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Text(appState.selectedTheme.title)
                    .vitalFont(.badge)
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(theme.accentSoft)
                    .clipShape(RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous))
            }

            Text("Escolha entre os \(AppThemeMode.classicModes.count) temas Clássicos ou as \(AppThemeMode.signatureModes.count) Signature Skins completas com personagens, cenários e Watch 42mm. A troca é imediata em todo o app.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            // Seção 1: Clássicos (3 temas em 1 linha simétrica)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                themeSectionHeader(title: "CLÁSSICOS", count: AppThemeMode.classicModes.count)

                LazyVGrid(columns: classicColumns, spacing: Theme.Spacing.xs) {
                    ForEach(AppThemeMode.classicModes) { mode in
                        themeOptionButton(mode, compact: true)
                    }
                }
            }

            // Seção 2: Signature Skins (grade de 2 colunas)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                themeSectionHeader(title: "SIGNATURE SKINS", count: AppThemeMode.signatureModes.count)

                LazyVGrid(columns: signatureColumns, spacing: Theme.Spacing.xs) {
                    ForEach(AppThemeMode.signatureModes) { mode in
                        themeOptionButton(mode, compact: false)
                    }
                }
            }

            if appState.selectedTheme == .eightBit {
                Toggle(isOn: $appState.eightBitSoundEnabled) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text("Sons 8-Bit")
                            .font(Theme.Typography.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(theme.textPrimary)
                        Text("Efeitos chiptune curtos nas ações principais. Respeita o modo silencioso e não pausa sua música.")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(theme.accent)
                .onChange(of: appState.eightBitSoundEnabled) { _, newValue in
                    if newValue {
                        appState.playEightBitSound(.confirm)
                    }
                }
                .padding(Theme.Spacing.sm)
                .background(theme.surfaceElevated)
                .overlay(
                    Rectangle()
                        .strokeBorder(theme.pixelInnerHighlight, lineWidth: 1.5)
                        .allowsHitTesting(false)
                )
            }
        }
        .vitalCard()
    }

    private func themeSectionHeader(title: String, count: Int) -> some View {
        HStack(spacing: Theme.Spacing.xs) {
            Text(title)
                .font(.system(size: 10.5, weight: .bold, design: theme.isArtDeco ? .serif : .rounded))
                .tracking(1.2)
                .foregroundStyle(theme.textSecondary)
            Rectangle()
                .fill(theme.border.opacity(0.65))
                .frame(height: 0.75)
            Text("\(count)")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(theme.textSecondary)
        }
    }

    private func themeOptionButton(_ mode: AppThemeMode, compact: Bool = false) -> some View {
        let preview = ThemePalette.forMode(mode)
        let isSelected = appState.selectedTheme == mode
        let swatchRadius: CGFloat = (mode.isEightBit || mode.isArtDeco) ? 2 : (mode.isPitWall ? 4 : Theme.Radius.sm)
        let innerCardRadius: CGFloat = (mode.isEightBit || mode.isArtDeco) ? 1 : Theme.Spacing.tight
        let outerRadius: CGFloat = VitalTheme.Radii.adaptive(Theme.Radius.md, for: theme.mode)

        return Button {
            appState.selectedTheme = mode
            if mode == .eightBit {
                appState.playEightBitSound(.confirm)
            }
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                // Mini-prévia fiel da paleta de fundo, card e mini-chips de cor (swatch) do tema
                ZStack(alignment: .bottomLeading) {
                    RoundedRectangle(cornerRadius: swatchRadius, style: .continuous)
                        .fill(preview.background)

                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        HStack(spacing: 3.5) {
                            RoundedRectangle(cornerRadius: (mode.isEightBit || mode.isArtDeco) ? 1 : 99, style: .continuous)
                                .fill(preview.accent)
                                .frame(width: Theme.Sizes.accentDotSize, height: Theme.Sizes.accentDotSize)
                            RoundedRectangle(cornerRadius: (mode.isEightBit || mode.isArtDeco) ? 1 : 99, style: .continuous)
                                .fill(preview.metricHRV)
                                .frame(width: Theme.Sizes.accentDotSize, height: Theme.Sizes.accentDotSize)
                            RoundedRectangle(cornerRadius: (mode.isEightBit || mode.isArtDeco) ? 1 : 99, style: .continuous)
                                .fill(preview.metricCalories)
                                .frame(width: Theme.Sizes.accentDotSize, height: Theme.Sizes.accentDotSize)
                            Spacer(minLength: 0)
                            if isSelected {
                                VitalSymbol("checkmark.circle.fill")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(theme.accent)
                            }
                        }

                        RoundedRectangle(cornerRadius: innerCardRadius, style: .continuous)
                            .fill(preview.surface)
                            .frame(height: compact ? 20 : Theme.Sizes.themeSwatchCardHeight)
                            .overlay(
                                HStack(spacing: Theme.Spacing.xxs) {
                                    RoundedRectangle(cornerRadius: (mode.isEightBit || mode.isArtDeco) ? 0 : 99, style: .continuous)
                                        .fill(preview.metricDistance)
                                        .frame(height: Theme.Sizes.themeSwatchBarHeight)
                                    RoundedRectangle(cornerRadius: (mode.isEightBit || mode.isArtDeco) ? 0 : 99, style: .continuous)
                                        .fill(preview.metricHeroLime)
                                        .frame(height: Theme.Sizes.themeSwatchBarHeight)
                                }
                                .padding(.horizontal, Theme.Spacing.tight)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: innerCardRadius, style: .continuous)
                                    .strokeBorder(preview.border, lineWidth: (mode.isEightBit || mode.isArtDeco) ? 1.2 : Theme.Sizes.softBorderWidth)
                            )
                    }
                    .padding(compact ? 5 : Theme.Spacing.tight)
                }
                .frame(height: compact ? 44 : Theme.Sizes.themeSwatchHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: swatchRadius, style: .continuous)
                        .strokeBorder(
                            isSelected ? theme.accent : (mode.isEightBit ? preview.pixelInnerHighlight : (mode.isArtDeco ? preview.artDecoGold.opacity(0.65) : theme.border)),
                            lineWidth: isSelected ? Theme.Sizes.themeSwatchSelectedBorderWidth : Theme.Sizes.borderWidth
                        )
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(mode.title)
                        .font(
                            mode.isEightBit
                                ? PixelFont.font(size: 11, bold: false, relativeTo: .caption2)
                                : (mode.isPitWall
                                    ? Font.system(size: 11.5, weight: .bold, design: .monospaced)
                                    : (mode.isArtDeco
                                        ? Font.system(size: 11.5, weight: .semibold, design: .serif)
                                        : (mode.isSolarpunk ? Font.system(size: 12, weight: .bold, design: .serif) : Theme.Typography.captionBold)))
                        )
                        .foregroundStyle(isSelected ? theme.accent : theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                    Text(mode.subtitle)
                        .font(.system(size: compact ? 10 : 11, weight: .regular))
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
            }
            .padding(compact ? 6 : Theme.Spacing.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: outerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                    .strokeBorder(
                        isSelected ? theme.accent : theme.border,
                        lineWidth: isSelected ? Theme.Sizes.themeSwatchSelectedBorderWidth : Theme.Sizes.borderWidth
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Tema \(mode.title), \(mode.subtitle)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - 0B. Perfil Pessoal & Biologia (Local no Aparelho)

    private var personalProfileCard: some View {
        let nameBinding = Binding<String>(
            get: { appState.localProfile.firstName },
            set: { newVal in
                var updated = appState.localProfile
                updated.firstName = newVal
                appState.localProfile = updated
            }
        )
        let ageValueBinding = Binding<Int>(
            get: { appState.localProfile.ageYearsOverride ?? appState.rawMetrics?.biometricProfile.ageYears ?? 32 },
            set: { newAge in
                var updated = appState.localProfile
                updated.ageYearsOverride = newAge
                appState.localProfile = updated
            }
        )
        let sexBinding = Binding<BiologicalSexOption>(
            get: { appState.localProfile.biologicalSexOverride ?? appState.rawMetrics?.biometricProfile.biologicalSex ?? .unspecified },
            set: { newSex in
                var updated = appState.localProfile
                updated.biologicalSexOverride = newSex
                appState.localProfile = updated
            }
        )
        let waistBinding = Binding<Int>(
            get: { Int((appState.localProfile.waistCircumferenceCm ?? appState.rawMetrics?.waistCircumferenceCm ?? 85.0).rounded()) },
            set: { newWaist in
                var updated = appState.localProfile
                updated.waistCircumferenceCm = Double(newWaist)
                appState.localProfile = updated
            }
        )

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Label("Perfil & Biologia", systemImage: "person.text.rectangle.fill")
                .font(Theme.Typography.headline)
                .foregroundStyle(theme.textPrimary)

            Text("Salvo apenas no seu aparelho. Usado na saudação da Home e como fallback caso idade, sexo ou cintura não estejam preenchidos no Apple Saúde.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Primeiro nome (opcional)")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)

                TextField("Ex.: Alex", text: nameBinding)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)
                    .textInputAutocapitalization(.words)
                    .padding(Theme.Spacing.sm)
                    .background(theme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
                    )
            }

            Stepper(value: ageValueBinding, in: 15...100, step: 1) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Idade (fallback Biologia)")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Text("\(ageValueBinding.wrappedValue) anos • FCmáx Nes/HUNT: \(Int(BiologicalAgeEngine.nesHuntMaxHeartRate(ageYears: Double(ageValueBinding.wrappedValue)).rounded())) bpm")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.accent)
                        .monospacedDigit()
                }
            }
            .padding(Theme.Spacing.sm)
            .background(theme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

            HStack(spacing: Theme.Spacing.xs) {
                Text("Sexo biológico")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Picker("Sexo biológico", selection: sexBinding) {
                    Text("Não inf.").tag(BiologicalSexOption.unspecified)
                    Text("Masculino").tag(BiologicalSexOption.male)
                    Text("Feminino").tag(BiologicalSexOption.female)
                }
                .pickerStyle(.menu)
                .tint(theme.accent)
            }
            .padding(Theme.Spacing.sm)
            .background(theme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

            Stepper(value: waistBinding, in: 55...150, step: 1) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Circunferência abdominal (NTNU/HUNT)")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Text("\(waistBinding.wrappedValue) cm")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.metricDistance)
                        .monospacedDigit()
                }
            }
            .padding(Theme.Spacing.sm)
            .background(theme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

            NavigationLink {
                ScrollView {
                    JournalView(appState: appState)
                        .padding(Theme.Spacing.md)
                }
                .background(theme.background)
                .navigationTitle("Diário & Check-in")
                .navigationBarTitleDisplayMode(.inline)
            } label: {
                auditNavRow(
                    title: "Diário, Check-in & Hooper (Watch)",
                    subtitle: "Tags diárias, notas e sincronização com o Apple Watch",
                    icon: "book.closed.fill"
                )
            }
            .buttonStyle(.plain)
        }
        .vitalCard()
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
                updated.maxHeartRateIsCustom = true
                appState.updateGoals(updated)
            }
        )

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Label("Metas Pessoais", vitalSymbol: "target")
                .font(Theme.Typography.headline)
                .foregroundStyle(theme.textPrimary)

            Text("Alterar a meta de sono recalcula imediatamente o Sleep Score e a Bateria Corporal.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Stepper(
                value: sleepBinding,
                in: UserGoals.sleepMinMinutes...UserGoals.sleepMaxMinutes,
                step: UserGoals.sleepStepMinutes
            ) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Meta de Sono")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Text(appState.userGoals.formattedSleepTarget)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.metricSleep)
                }
            }
            .padding(Theme.Spacing.sm)
            .background(theme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

            Stepper(
                value: stepsBinding,
                in: UserGoals.stepsMin...UserGoals.stepsMax,
                step: UserGoals.stepsStep
            ) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Meta de Passos")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Text("\(Self.formatInt(appState.userGoals.stepsTarget)) passos")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.metricDistance)
                }
            }
            .padding(Theme.Spacing.sm)
            .background(theme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

            Stepper(
                value: energyBinding,
                in: UserGoals.activeEnergyMinKcal...UserGoals.activeEnergyMaxKcal,
                step: UserGoals.activeEnergyStepKcal
            ) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Meta de Calorias Ativas")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Text("\(Self.formatInt(appState.userGoals.activeEnergyTargetKcal)) kcal")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.metricCalories)
                }
            }
            .padding(Theme.Spacing.sm)
            .background(theme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

            Stepper(
                value: maxHRBinding,
                in: UserGoals.maxHeartRateMinBpm...UserGoals.maxHeartRateMaxBpm,
                step: UserGoals.maxHeartRateStepBpm
            ) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("FC Máxima (Zonas Z1–Z5)")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Text("\(appState.userGoals.maxHeartRateBpm) bpm")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.metricHeartRate)
                }
            }
            .padding(Theme.Spacing.sm)
            .background(theme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

            Toggle(isOn: $appState.allowAwakeMicroRecharge) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Micro-recarga em repouso acordado")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Text("Desligado: descansar apenas desacelera a queda. Ligado: repouso profundo sustentado >= 20 min aplica micro-recarga suave.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(theme.accent)
            .padding(Theme.Spacing.sm)
            .background(theme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
        }
        .vitalCard()
    }

    // MARK: - 1B. Assistente IA (Local & Nuvem)

    private var aiAssistantSettingsCard: some View {
        let modeBinding = Binding<AgentMode>(
            get: { assistant.agentSettings.mode },
            set: { newMode in
                assistant.agentSettings.mode = newMode
                connectionTestMessage = nil
            }
        )
        let baseURLBinding = Binding<String>(
            get: { assistant.agentSettings.baseURL },
            set: { assistant.agentSettings.baseURL = $0 }
        )
        let modelIDBinding = Binding<String>(
            get: { assistant.agentSettings.modelID },
            set: { assistant.agentSettings.modelID = $0 }
        )
        let fallbackBinding = Binding<Bool>(
            get: { assistant.agentSettings.autoFallbackToLocalWhenOffline },
            set: { assistant.agentSettings.autoFallbackToLocalWhenOffline = $0 }
        )

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Label("Assistente IA (Local & Nuvem)", vitalSymbol: "sparkles")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Text(assistant.activeProviderBadge)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(theme.accentSoft)
                    .clipShape(Capsule())
            }

            Text("Escolha entre o modelo offline no iPhone (Qwen 1.7B) ou uma API compatível com OpenAI. Apenas métricas agregadas são enviadas — nunca coordenadas GPS.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: Theme.Spacing.xxs) {
                ForEach(AgentMode.allCases) { mode in
                    let isSelected = modeBinding.wrappedValue == mode
                    Button {
                        modeBinding.wrappedValue = mode
                    } label: {
                        Text(mode.title)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(
                                isSelected ? theme.onAccent : theme.textSecondary
                            )
                            .lineLimit(1)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Theme.Spacing.xs)
                            .padding(.horizontal, Theme.Spacing.xs)
                            .background(
                                isSelected ? theme.accent : theme.surfaceElevated,
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(Theme.Spacing.xxs)
            .background(theme.surfaceElevated, in: Capsule())

            if assistant.agentSettings.mode == .cloud {
                cloudSettingsContent(
                    baseURLBinding: baseURLBinding,
                    modelIDBinding: modelIDBinding,
                    fallbackBinding: fallbackBinding
                )
            } else {
                localSettingsContent
            }
        }
        .vitalCard()
    }

    private var localSettingsContent: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text("Modelo Offline (MLX)")
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.textSecondary)

            ForEach(LocalModelOption.allCases) { option in
                let isSelected = assistant.selectedModel == option
                Button {
                    assistant.selectedModel = option
                } label: {
                    HStack(spacing: Theme.Spacing.xs) {
                        VitalSymbol(isSelected ? "checkmark.circle.fill" : "circle")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(isSelected ? theme.statusGood : theme.textSecondary)

                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Text(option.title)
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(theme.textPrimary)
                            Text(option.detail)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(theme.textSecondary)
                                .multilineTextAlignment(.leading)
                        }

                        Spacer(minLength: Theme.Spacing.xs)

                        Text(option.approxSize)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.textSecondary)
                            .monospacedDigit()
                    }
                    .padding(Theme.Spacing.sm)
                    .background(theme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func cloudSettingsContent(
        baseURLBinding: Binding<String>,
        modelIDBinding: Binding<String>,
        fallbackBinding: Binding<Bool>
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text("Presets de Endpoint")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)

                HStack(spacing: Theme.Spacing.xs) {
                    ForEach(CloudProviderPreset.allCases) { preset in
                        let isActive = assistant.agentSettings.activePreset == preset
                        Button {
                            assistant.applyPreset(preset)
                            connectionTestMessage = nil
                        } label: {
                            Text(preset.title)
                                .font(Theme.Typography.captionBold)
                                .foregroundStyle(
                                    isActive ? theme.onAccent : theme.textPrimary
                                )
                                .padding(.horizontal, Theme.Spacing.sm)
                                .padding(.vertical, Theme.Spacing.xs)
                                .background(
                                    isActive ? theme.accent : theme.surfaceElevated,
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            isActive ? theme.accent : theme.border,
                                            lineWidth: Theme.Sizes.borderWidth
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("URL Base (compatível com OpenAI)")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)

                TextField("https://integrate.api.nvidia.com/v1", text: baseURLBinding)
                    .font(Theme.Typography.mono)
                    .foregroundStyle(theme.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .padding(Theme.Spacing.sm)
                    .background(theme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
                    )
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("ID do Modelo")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)

                TextField("nvidia/nemotron-3-ultra-550b-a55b", text: modelIDBinding)
                    .font(Theme.Typography.mono)
                    .foregroundStyle(theme.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(Theme.Spacing.sm)
                    .background(theme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
                    )
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text("API Key (Keychain do iOS)")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)

                    Spacer(minLength: Theme.Spacing.xs)

                    Text(assistant.hasStoredAPIKey ? "Salva no Keychain" : "Não configurada")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(
                            assistant.hasStoredAPIKey
                                ? theme.liveBadgeForeground
                                : theme.warningForeground
                        )
                        .padding(.horizontal, Theme.Spacing.xs)
                        .padding(.vertical, Theme.Spacing.xxs)
                        .background(
                            assistant.hasStoredAPIKey
                                ? theme.liveBadgeBackground
                                : theme.warningSoft
                        )
                        .clipShape(Capsule())
                }

                SecureField("Cole sua API Key aqui…", text: $apiKeyDraft)
                    .font(Theme.Typography.mono)
                    .foregroundStyle(theme.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(Theme.Spacing.sm)
                    .background(theme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
                    )

                HStack(spacing: Theme.Spacing.xs) {
                    Button {
                        saveDraftAPIKey()
                    } label: {
                        Text("Salvar Chave")
                            .font(Theme.Typography.captionBold)
                    }
                    .vitalGlassButtonStyle(prominent: true)
                    .tint(theme.accent)
                    .disabled(apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if assistant.hasStoredAPIKey {
                        Button(role: .destructive) {
                            removeStoredAPIKey()
                        } label: {
                            Text("Apagar Chave")
                                .font(Theme.Typography.captionBold)
                        }
                        .vitalGlassButtonStyle()
                    }
                }

                if let keyFeedbackMessage {
                    Text(keyFeedbackMessage)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(
                            keyFeedbackIsError ? theme.errorForeground : theme.liveBadgeForeground
                        )
                }
            }

            Toggle(isOn: fallbackBinding) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Fallback automático para Qwen 1.7B sem internet")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Text("Redireciona para o modelo local se a nuvem falhar por falta de conexão ou timeout.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                }
            }
            .tint(theme.accent)
            .padding(Theme.Spacing.sm)
            .background(theme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))

            Button {
                Task { await runConnectionTest() }
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    if isTestingConnection {
                        ProgressView()
                            .tint(theme.onAccent)
                    } else {
                        VitalSymbol("bolt.horizontal.fill")
                    }
                    Text(isTestingConnection ? "Testando conexão…" : "Testar Conexão")
                    Spacer(minLength: 0)
                }
                .font(Theme.Typography.subheadline)
                .frame(maxWidth: .infinity, minHeight: Theme.Sizes.buttonMinHeight)
            }
            .vitalGlassButtonStyle(prominent: true)
            .tint(theme.accent)
            .disabled(isTestingConnection)

            if let connectionTestMessage {
                Text(connectionTestMessage)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(
                        connectionTestSucceeded ? theme.liveBadgeForeground : theme.errorForeground
                    )
                    .padding(Theme.Spacing.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        connectionTestSucceeded ? theme.liveBadgeBackground : theme.errorSoft
                    )
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
            }
        }
    }

    private func saveDraftAPIKey() {
        do {
            try assistant.saveCloudAPIKey(apiKeyDraft)
            apiKeyDraft = ""
            keyFeedbackIsError = false
            keyFeedbackMessage = "API Key salva com segurança no Keychain."
            connectionTestMessage = nil
        } catch {
            keyFeedbackIsError = true
            keyFeedbackMessage = error.localizedDescription
        }
    }

    private func removeStoredAPIKey() {
        do {
            try assistant.clearCloudAPIKey()
            apiKeyDraft = ""
            keyFeedbackIsError = false
            keyFeedbackMessage = "API Key removida do Keychain."
            connectionTestMessage = nil
        } catch {
            keyFeedbackIsError = true
            keyFeedbackMessage = error.localizedDescription
        }
    }

    private func runConnectionTest() async {
        isTestingConnection = true
        defer { isTestingConnection = false }

        if !apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            do {
                try assistant.saveCloudAPIKey(apiKeyDraft)
                apiKeyDraft = ""
            } catch {
                // Antes o erro sumia, o rascunho era apagado e o teste rodava com a chave antiga.
                keyFeedbackIsError = true
                keyFeedbackMessage = error.localizedDescription
                connectionTestSucceeded = false
                connectionTestMessage = nil
                return
            }
        }

        let result = await assistant.testCloudConnection()
        connectionTestSucceeded = result.success
        connectionTestMessage = result.message
    }

    // MARK: - 2. Backup e Restauração (JSON)

    private var backupAndRestoreCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Label("Backup e Restauração (JSON)", vitalSymbol: "doc.badge.arrow.up.fill")
                .font(Theme.Typography.headline)
                .foregroundStyle(theme.textPrimary)

            Text("Salve suas metas e histórico de Journal em JSON local para restaurar após qualquer reinstalação.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                prepareExport()
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    VitalSymbol("square.and.arrow.up")
                    Text("Exportar Journal e Metas (JSON)")
                    Spacer(minLength: 0)
                }
                .font(Theme.Typography.subheadline)
                .frame(maxWidth: .infinity, minHeight: Theme.Sizes.buttonMinHeight)
            }
            .vitalGlassButtonStyle(prominent: true)
            .tint(theme.accent)

            Button {
                isImportingJSON = true
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    VitalSymbol("square.and.arrow.down")
                    Text("Importar Backup (JSON)")
                    Spacer(minLength: 0)
                }
                .font(Theme.Typography.subheadline)
                .frame(maxWidth: .infinity, minHeight: Theme.Sizes.buttonMinHeight)
            }
            .vitalGlassButtonStyle()

            if let msg = backupMessage {
                Text(msg)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(
                        backupIsError ? theme.errorForeground : theme.liveBadgeForeground
                    )
                    .padding(Theme.Spacing.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        backupIsError ? theme.errorSoft : theme.liveBadgeBackground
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
                .foregroundStyle(theme.textPrimary)

            HStack(spacing: Theme.Spacing.xs) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Modo atual")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                    Text(appState.modeLabel)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                }

                Spacer(minLength: Theme.Spacing.xs)

                Button {
                    appState.toggleMode()
                } label: {
                    Text("Alternar Real / Mock")
                        .font(Theme.Typography.captionBold)
                }
                .vitalGlassButtonStyle(prominent: true)
                .tint(theme.accent)
                .disabled(appState.isBusy)
            }

            VitalHairlineDivider()

            HStack(spacing: Theme.Spacing.xs) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Cache Biométrico (60 Dias)")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Text(cacheSubtitle)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: Theme.Spacing.xs)

                Button(role: .destructive) {
                    appState.clearAllCache()
                } label: {
                    Text("Limpar Cache")
                        .font(Theme.Typography.captionBold)
                }
                .vitalGlassButtonStyle()
            }
        }
        .vitalCard()
    }

    private var cacheSubtitle: String {
        if let cleared = appState.lastCacheClearDate {
            let time = cleared.formatted(Date.FormatStyle(date: .omitted, time: .standard))
            return "Limpo às \(time)."
        }
        return "Força recálculo completo dos últimos 60 dias."
    }

    private var wellnessDisclaimerFooter: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.xs) {
            VitalSymbol("info.circle")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
            Text("O VitalPulse não é um dispositivo médico e não substitui orientação profissional.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Theme.Spacing.xs)
        .padding(.vertical, Theme.Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 4. Ferramentas de Auditoria & Diagnóstico

    private var auditNavigationCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Auditoria & Diagnóstico")
                .font(Theme.Typography.headline)
                .foregroundStyle(theme.textPrimary)

            NavigationLink {
                ScrollView {
                    VitalsCalculationsView(appState: appState)
                        .padding(Theme.Spacing.md)
                }
                .background(theme.background)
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
                .background(theme.background)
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
                .background(theme.background)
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
            VitalSymbol(icon)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.accent)
                .frame(
                    width: Theme.Sizes.dateNavButtonSize,
                    height: Theme.Sizes.dateNavButtonSize
                )
                .background(theme.accentSoft)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)
                Text(subtitle)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }

            Spacer(minLength: Theme.Spacing.xs)

            VitalSymbol("chevron.right")
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.textSecondary)
        }
        .padding(Theme.Spacing.sm)
        .background(theme.surfaceElevated)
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
            backupMessage = "Erro ao preparar JSON: \(error.localizedDescription)"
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
