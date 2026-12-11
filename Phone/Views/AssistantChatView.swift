import SwiftUI
import UIKit

/// Tela de Chat com o Assistente de IA redesenhada (v4 Editorial):
/// - Preserva 100% do motor híbrido (`HealthAssistant`: Qwen 1.7B local MLX + API Nuvem com Keychain + fallback offline)
/// - Brilho ambiente lavanda/violeta suave no topo dissolvendo no fundo do tema ativo (Claro / Escuro / Mega Escuro)
/// - Barra superior flutuante em Liquid Glass (`=` histórico, orb brilhante + `Novo chat`, cápsula dupla configurações + `X`)
/// - Respostas editoriais sem balões pesados com ações sutis (`Copiar`, `Gostei`, `Não gostei`) e sugestões `↳` clicáveis
/// - Compositor flutuante inferior com faixa lavanda do motor ativo + `"Configurar →"`, botão `+`, pílula de modo e botão `↑`
struct AssistantChatView: View {
    @Bindable var appState: AppState
    @Bindable var assistant: HealthAssistant
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var draft: String = ""
    @State private var copiedMessageID: UUID?
    @State private var messageReactions: [UUID: Reaction] = [:]
    @State private var isHistoryDrawerPresented: Bool = false
    @State private var mockDemoMessages: [AssistantMessage] = []
    @FocusState private var isInputFocused: Bool

    private enum Reaction: Equatable {
        case liked
        case disliked
    }

    private enum ComposerDisplayMode: String, CaseIterable, Identifiable {
        case adaptive = "Adaptativo"
        case local = "Local"
        case cloud = "Nuvem"

        var id: String { rawValue }
    }

    private var activeDisplayMode: ComposerDisplayMode {
        switch assistant.agentSettings.mode {
        case .local:
            return .local
        case .cloud:
            return assistant.agentSettings.autoFallbackToLocalWhenOffline ? .adaptive : .cloud
        }
    }

    private var engineStripLabel: String {
        switch activeDisplayMode {
        case .adaptive:
            return "VitalPulse IA • Adaptativo (Nuvem / Local)"
        case .local:
            return "VitalPulse IA • Local (\(assistant.selectedModel.title))"
        case .cloud:
            return "VitalPulse IA • Nuvem (\(assistant.agentSettings.shortCloudModelBadge))"
        }
    }

    private var isUsingMockPreview: Bool {
        appState.isMockMode && !assistant.isReadyForInput
    }

    private var displayedMessages: [AssistantMessage] {
        isUsingMockPreview ? mockDemoMessages : assistant.messages
    }

    private var contextualFollowUps: [String] {
        let status = appState.effectiveActivityStatus
        if status == .sick || status == .injured {
            return [
                "Como adaptar minha rotina de sono enquanto me recupero?",
                "Minha VFC (SDNN) já mostra sinais de estabilização?",
                "Qual meta de descanso faz sentido para hoje?"
            ]
        }
        return [
            "Como o cochilo da tarde impactou minha Bateria Corporal?",
            "Estou com boa reserva para um treino moderado amanhã?",
            "Como minha VFC (SDNN) e meu sono evoluíram nos últimos 30 dias?"
        ]
    }

    private let starterPrompts = [
        "Por que minha Bateria Corporal está nesse nível hoje?",
        "Como foi a qualidade do meu sono e regularidade?",
        "O que mais influencia minha Idade Biológica hoje?",
        "Como minha VFC (SDNN) variou na última semana?"
    ]

    var body: some View {
        ZStack(alignment: .top) {
            theme.chatAmbientBackground()
                .ignoresSafeArea()

            VStack(spacing: 0) {
                floatingTopBar
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.top, Theme.Spacing.sm)
                    .padding(.bottom, Theme.Spacing.xs)

                mainBodyContent

                if assistant.isReadyForInput || isUsingMockPreview {
                    floatingBottomComposer
                        .padding(.horizontal, Theme.Spacing.md)
                        .padding(.top, Theme.Spacing.xs)
                        .padding(.bottom, Theme.Spacing.sm)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
        .sheet(isPresented: $isHistoryDrawerPresented) {
            sessionContextSheet
        }
        .onAppear {
            if let seed = appState.consumeCoachChatSeed() {
                if isUsingMockPreview {
                    mockDemoMessages = [
                        AssistantMessage(role: .assistant, text: seed.openingMessage, modelBadge: "Coach IA")
                    ]
                } else {
                    assistant.seedConversation(withAssistantMessage: seed.openingMessage)
                }
                draft = seed.suggestedQuestion
                return
            }
            if isUsingMockPreview && mockDemoMessages.isEmpty {
                seedSyntheticMockConversation()
            }
        }
        .task(id: "\(assistant.agentSettings.mode.rawValue)-\(assistant.selectedModel.rawValue)") {
            if !appState.isMockMode && assistant.agentSettings.mode == .local && assistant.isSelectedModelDownloaded {
                await assistant.loadModel()
            }
        }
        .onDisappear {
            assistant.unload()
        }
    }

    // MARK: - 1. Barra Superior em Vidro Flutuante

    private var floatingTopBar: some View {
        VitalGlassContainer(spacing: Theme.Spacing.xs) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                // Esquerda: botão circular de histórico (=)
                Button {
                    isHistoryDrawerPresented = true
                } label: {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                        .frame(width: 40, height: 40)
                        .vitalGlassCircle(interactive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Contexto e histórico do chat")

                // Cápsula glass com esfera brilhante (orb) + "Novo chat"
                Button {
                    startNewChat()
                } label: {
                    HStack(spacing: 8) {
                        glowingOrb
                        Text("Novo chat")
                            .font(Theme.Typography.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .vitalGlassCapsule(interactive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Iniciar novo chat")

                Spacer(minLength: Theme.Spacing.xs)

                // Direita: cápsula dupla com configurações do assistente + botão fechar (X)
                HStack(spacing: 6) {
                    Button {
                        dismiss()
                        appState.isProfileSheetPresented = true
                    } label: {
                        Image(systemName: "sparkles")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.chatAccent)
                            .frame(width: 34, height: 34)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Configurar motor de IA")

                    Rectangle()
                        .fill(theme.border)
                        .frame(width: 1, height: 18)

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(theme.textPrimary)
                            .frame(width: 34, height: 34)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Fechar chat")
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .vitalGlassCapsule(interactive: true)
            }
        }
    }

    private var glowingOrb: some View {
        ZStack {
            Circle()
                .fill(theme.chatOrbHalo)
                .frame(width: 22, height: 22)
                .blur(radius: 3)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            theme.rangeIndicatorDotCenter,
                            theme.chatOrbCore,
                            theme.chatAccent
                        ],
                        center: .topLeading,
                        startRadius: 1,
                        endRadius: 11
                    )
                )
                .frame(width: 16, height: 16)
        }
        .accessibilityHidden(true)
    }

    // MARK: - 2. Conteúdo Principal (Chat Editorial vs. Setup Local/Nuvem)

    @ViewBuilder
    private var mainBodyContent: some View {
        if isUsingMockPreview {
            editorialConversationScrollView
        } else if assistant.agentSettings.mode == .cloud {
            if assistant.hasStoredAPIKey {
                editorialConversationScrollView
            } else {
                cloudSetupCard
            }
        } else {
            switch assistant.phase {
            case .idle:
                if assistant.isSelectedModelDownloaded {
                    statusPlaceholder(title: "Preparando \(assistant.selectedModel.title)…", progress: nil)
                } else {
                    localSetupCard
                }
            case .downloading(let fraction):
                statusPlaceholder(
                    title: "Baixando \(assistant.selectedModel.title) (\(assistant.selectedModel.approxSize))…",
                    progress: fraction
                )
            case .loading:
                statusPlaceholder(title: "Carregando modelo na memória…", progress: nil)
            case .failed(let message):
                failedPlaceholder(message)
            case .ready:
                editorialConversationScrollView
            }
        }
    }

    private var editorialConversationScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                    if displayedMessages.isEmpty {
                        editorialEmptyGreeting
                    } else {
                        ForEach(displayedMessages) { message in
                            if message.role == .user {
                                userPromptPill(message)
                                    .id(message.id)
                            } else {
                                assistantEditorialBlock(message)
                                    .id(message.id)
                            }
                        }

                        if !assistant.isGenerating {
                            followUpSuggestionsList
                        }
                    }

                    Text("Respostas de bem-estar geradas por IA com base nos dados de \(appState.formattedSelectedDate). O VitalPulse não é um dispositivo médico e não substitui orientação profissional.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary.opacity(0.82))
                        .multilineTextAlignment(.leading)
                        .padding(.top, Theme.Spacing.xs)
                        .id("chat_footer")
                }
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.top, Theme.Spacing.sm)
                .padding(.bottom, Theme.Spacing.md)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: displayedMessages.last?.text) { _, _ in
                guard assistant.isGenerating || displayedMessages.count > 2 else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                    proxy.scrollTo("chat_footer", anchor: .bottom)
                }
            }
        }
    }

    private var editorialEmptyGreeting: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text("✨ Como posso ajudar hoje?")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .tracking(-0.4)
                    .foregroundStyle(theme.textPrimary)

                Text("Analiso seu sono, Bateria Corporal, cochilos, VFC, treinos e Status de Atividade (\(appState.effectiveActivityStatus.title)) com total privacidade.")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textSecondary)
                    .lineSpacing(3)
            }
            .padding(.top, Theme.Spacing.md)

            VStack(spacing: 0) {
                ForEach(Array(starterPrompts.enumerated()), id: \.offset) { idx, prompt in
                    followUpRow(prompt)
                    if idx < starterPrompts.count - 1 {
                        VitalHairlineDivider()
                    }
                }
            }
        }
    }

    private func userPromptPill(_ message: AssistantMessage) -> some View {
        HStack {
            Spacer(minLength: 44)
            Text(message.text)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.textPrimary)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background(
                    theme.surfaceElevated,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(theme.border, lineWidth: Theme.Sizes.softBorderWidth)
                )
        }
    }

    /// Resposta editorial limpa (sem balão pesado): título em negrito opcional + parágrafos
    /// com ótimo respiro e barra sutil de ações (`Copiar`, `Gostei`, `Não gostei`).
    private func assistantEditorialBlock(_ message: AssistantMessage) -> some View {
        let parsed = splitEditorialTitleAndBody(message.text)
        let reaction = messageReactions[message.id]

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            if message.text.isEmpty && assistant.isGenerating {
                HStack(spacing: Theme.Spacing.xs) {
                    ProgressView()
                        .tint(theme.chatAccent)
                    Text("Analisando seus sinais de bem-estar…")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textSecondary)
                }
                .padding(.vertical, Theme.Spacing.xs)
            } else {
                if let title = parsed.title {
                    Text(title)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .tracking(-0.3)
                        .foregroundStyle(theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !parsed.body.isEmpty {
                    Text(LocalizedStringKey(parsed.body))
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(theme.textPrimary.opacity(0.92))
                        .lineSpacing(5)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let notice = message.notice, !notice.isEmpty {
                    Text(notice)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.warningForeground)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, Theme.Spacing.xs)
                        .background(theme.warningSoft, in: RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                }

                // Linha sutil de ações abaixo da resposta: Copiar, Gostei, Não gostei
                HStack(spacing: Theme.Spacing.md) {
                    Button {
                        UIPasteboard.general.string = message.text
                        copiedMessageID = message.id
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                            if copiedMessageID == message.id {
                                copiedMessageID = nil
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: copiedMessageID == message.id ? "checkmark" : "doc.on.doc")
                                .font(.system(size: 12, weight: .medium))
                            Text(copiedMessageID == message.id ? "Copiado" : "Copiar")
                                .font(Theme.Typography.caption)
                        }
                        .foregroundStyle(copiedMessageID == message.id ? theme.statusGood : theme.textSecondary)
                    }
                    .buttonStyle(.plain)

                    Button {
                        messageReactions[message.id] = (reaction == .liked) ? nil : .liked
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: reaction == .liked ? "hand.thumbsup.fill" : "hand.thumbsup")
                                .font(.system(size: 12, weight: .medium))
                            Text("Gostei")
                                .font(Theme.Typography.caption)
                        }
                        .foregroundStyle(reaction == .liked ? theme.chatAccent : theme.textSecondary)
                    }
                    .buttonStyle(.plain)

                    Button {
                        messageReactions[message.id] = (reaction == .disliked) ? nil : .disliked
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: reaction == .disliked ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                                .font(.system(size: 12, weight: .medium))
                            Text("Não gostei")
                                .font(Theme.Typography.caption)
                        }
                        .foregroundStyle(reaction == .disliked ? theme.warningForeground : theme.textSecondary)
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 0)
                }
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 3. Sugestões de Continuação Clicáveis (`↳`)

    private var followUpSuggestionsList: some View {
        VStack(alignment: .leading, spacing: 0) {
            VitalHairlineDivider()
                .padding(.bottom, Theme.Spacing.xs)

            ForEach(Array(contextualFollowUps.enumerated()), id: \.offset) { idx, question in
                followUpRow(question)
                if idx < contextualFollowUps.count - 1 {
                    VitalHairlineDivider()
                }
            }
        }
    }

    private func followUpRow(_ text: String) -> some View {
        Button {
            sendPrompt(text)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "arrow.turn.down.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.chatAccent)
                    .padding(.top, 2)

                Text(text)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 4. Compositor Flutuante Inferior (Faixa Lavanda + Campo + `+` + Modo + `↑`)

    private var floatingBottomComposer: some View {
        let shadow = theme.cardShadow

        return VStack(spacing: 0) {
            // Faixa superior translúcida lavanda mostrando motor ativo + "Configurar →"
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: "sparkles")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.chatAccent)

                Text(engineStripLabel)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Spacer(minLength: Theme.Spacing.xs)

                Button {
                    dismiss()
                    appState.isProfileSheetPresented = true
                } label: {
                    Text("Configurar →")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.chatAccent)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(theme.chatComposerStripBg)

            // Área de digitação + controles inferiores
            VStack(spacing: 10) {
                TextField("Pergunte ao VitalPulse...", text: $draft, axis: .vertical)
                    .font(Theme.Typography.body)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1...4)
                    .focused($isInputFocused)
                    .submitLabel(.send)
                    .onSubmit {
                        let current = draft
                        draft = ""
                        sendPrompt(current)
                    }

                HStack(spacing: Theme.Spacing.xs) {
                    // Botão `+` (atalhos de tópicos biométricos)
                    Menu {
                        Button("Analisar sono e cochilos") {
                            sendPrompt("Analise meu sono principal e cochilos de hoje.")
                        }
                        Button("Explicar minha Bateria Corporal") {
                            sendPrompt("Por que minha Bateria Corporal variou assim hoje?")
                        }
                        Button("Resumo da minha Idade Biológica") {
                            sendPrompt("Quais hábitos mais ajudam a reduzir minha Idade Biológica?")
                        }
                        Button("Evolução da VFC (SDNN)") {
                            sendPrompt("Como minha VFC (SDNN) evoluiu no último mês?")
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(theme.textPrimary)
                            .frame(width: 32, height: 32)
                            .background(theme.surfaceElevated, in: Circle())
                            .overlay(
                                Circle().strokeBorder(theme.border, lineWidth: Theme.Sizes.softBorderWidth)
                            )
                    }
                    .accessibilityLabel("Inserir tópico rápido")

                    // Pílula de modo: Adaptativo / Local / Nuvem
                    Menu {
                        Button {
                            assistant.agentSettings.mode = .cloud
                            assistant.agentSettings.autoFallbackToLocalWhenOffline = true
                        } label: {
                            Label("Adaptativo", systemImage: activeDisplayMode == .adaptive ? "checkmark" : "sparkles")
                        }
                        Button {
                            assistant.agentSettings.mode = .local
                        } label: {
                            Label("Local (Qwen 1.7B)", systemImage: activeDisplayMode == .local ? "checkmark" : "iphone")
                        }
                        Button {
                            assistant.agentSettings.mode = .cloud
                            assistant.agentSettings.autoFallbackToLocalWhenOffline = false
                        } label: {
                            Label("Nuvem (API)", systemImage: activeDisplayMode == .cloud ? "checkmark" : "cloud")
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: modeSymbol(activeDisplayMode))
                                .font(.system(size: 11, weight: .semibold))
                            Text(activeDisplayMode.rawValue)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundStyle(theme.textPrimary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(theme.surfaceElevated, in: Capsule())
                        .overlay(
                            Capsule().strokeBorder(theme.border, lineWidth: Theme.Sizes.softBorderWidth)
                        )
                    }

                    Spacer(minLength: Theme.Spacing.xs)

                    // Botão circular de envio (↑) ou parar
                    let canSend = assistant.isGenerating || !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    Button {
                        if assistant.isGenerating {
                            assistant.stopGenerating()
                        } else {
                            let current = draft
                            draft = ""
                            sendPrompt(current)
                        }
                    } label: {
                        Image(systemName: assistant.isGenerating ? "stop.fill" : "arrow.up")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(canSend ? theme.onAccent : theme.textSecondary)
                            .frame(width: 34, height: 34)
                            .background(
                                canSend ? theme.chatAccent : theme.surfaceElevated,
                                in: Circle()
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSend)
                    .accessibilityLabel(assistant.isGenerating ? "Parar resposta" : "Enviar pergunta")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(theme.surface)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
        )
        .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
    }

    // MARK: - 5. Estados de Setup / Download / Falha (Mesmo visual lavanda)

    private var localSetupCard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                    Image(systemName: "lock.shield.fill")
                        .font(Theme.Typography.title)
                        .foregroundStyle(theme.chatAccent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("IA 100% no seu iPhone")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.textPrimary)
                        Text("O modelo open source roda localmente no aparelho. Seus dados de saúde não saem do iPhone e funcionam sem internet após o download.")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                }
                .vitalCard()

                Text("Escolha o modelo local")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)

                ForEach(LocalModelOption.allCases) { option in
                    let isSelected = option == assistant.selectedModel
                    Button {
                        assistant.selectedModel = option
                    } label: {
                        HStack(spacing: Theme.Spacing.sm) {
                            Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(isSelected ? theme.chatAccent : theme.textSecondary)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(option.title)
                                        .font(Theme.Typography.subheadline)
                                        .fontWeight(.semibold)
                                        .foregroundStyle(theme.textPrimary)
                                    Spacer()
                                    Text(option.approxSize)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(theme.textSecondary)
                                }
                                Text(option.detail)
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(theme.textSecondary)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        .vitalCard(padding: Theme.Spacing.sm)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    Task { await assistant.loadModel() }
                } label: {
                    Text("Baixar modelo (\(assistant.selectedModel.approxSize))")
                        .font(Theme.Typography.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.xs)
                }
                .vitalGlassButtonStyle(prominent: true)
                .tint(theme.chatAccent)

                Button {
                    dismiss()
                    appState.isProfileSheetPresented = true
                } label: {
                    Text("Prefere usar API na Nuvem? Configurar no Perfil →")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.chatAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.xs)
                }
                .buttonStyle(.plain)
            }
            .padding(Theme.Spacing.md)
        }
    }

    private var cloudSetupCard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                    Image(systemName: "sparkles")
                        .font(Theme.Typography.title)
                        .foregroundStyle(theme.chatAccent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Modo Nuvem sem API Key")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.textPrimary)
                        Text("Salve sua API Key com segurança no Keychain do iOS em Perfil > Assistente IA, ou troque para o modelo local Qwen 1.7B.")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                }
                .vitalCard()

                Button {
                    dismiss()
                    appState.isProfileSheetPresented = true
                } label: {
                    Text("Configurar API no Perfil")
                        .font(Theme.Typography.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.xs)
                }
                .vitalGlassButtonStyle(prominent: true)
                .tint(theme.chatAccent)

                Button {
                    assistant.agentSettings.mode = .local
                } label: {
                    Text("Usar Qwen 1.7B Local (Offline)")
                        .font(Theme.Typography.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.xs)
                }
                .vitalGlassButtonStyle()
            }
            .padding(Theme.Spacing.md)
        }
    }

    private func statusPlaceholder(title: String, progress: Double?) -> some View {
        VStack(spacing: Theme.Spacing.md) {
            Spacer()
            if let progress {
                ProgressView(value: progress)
                    .tint(theme.chatAccent)
                Text("\(Int((progress * 100).rounded()))%")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            } else {
                ProgressView()
                    .tint(theme.chatAccent)
            }
            Text(title)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.textPrimary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(Theme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func failedPlaceholder(_ message: String) -> some View {
        VStack(spacing: Theme.Spacing.md) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(Theme.Typography.title)
                .foregroundStyle(theme.warningForeground)
            Text(message)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.textPrimary)
                .multilineTextAlignment(.center)
            HStack(spacing: Theme.Spacing.sm) {
                Button("Tentar de novo") {
                    Task { await assistant.loadModel() }
                }
                .vitalGlassButtonStyle(prominent: true)
                .tint(theme.chatAccent)

                Button("Configurar Nuvem") {
                    dismiss()
                    appState.isProfileSheetPresented = true
                }
                .vitalGlassButtonStyle()
            }
            Spacer()
        }
        .padding(Theme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var sessionContextSheet: some View {
        NavigationStack {
            List {
                Section("Contexto ativo") {
                    LabeledContent("Dia selecionado", value: appState.formattedFullLongDate)
                    LabeledContent("Status de Atividade", value: appState.effectiveActivityStatus.title)
                    LabeledContent("Motor", value: activeDisplayMode.rawValue)
                    LabeledContent("Mensagens nesta conversa", value: "\(displayedMessages.count)")
                }
                Section {
                    Button(role: .destructive) {
                        startNewChat()
                        isHistoryDrawerPresented = false
                    } label: {
                        Label("Limpar e iniciar novo chat", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("Sessão Atual")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar") { isHistoryDrawerPresented = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Actions & Helpers

    private func startNewChat() {
        assistant.clearConversation()
        mockDemoMessages.removeAll()
        copiedMessageID = nil
        messageReactions.removeAll()
    }

    private func sendPrompt(_ rawText: String) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if isUsingMockPreview {
            mockDemoMessages.append(AssistantMessage(role: .user, text: trimmed))
            let battery = appState.computedSummary?.bodyBattery.left ?? 74
            let sleepText = appState.rawMetrics?.sleepSummary.formattedTotalAsleep ?? "7h 28m"
            let napText = appState.computedSummary?.bodyBattery.naps.first?.formattedDuration ?? "0h 45m"
            let reply = """
            ✨ Resumo personalizado de bem-estar

            Com base nos dados de hoje (\(sleepText) de sono principal, cochilo de \(napText) e Bateria Corporal em \(battery)%), sua recuperação se mantém consistente dentro da sua faixa pessoal de 60 dias.

            Manter horários regulares de sono e respeitar intervalos leves após treinos ajuda a preservar tanto sua VFC (SDNN) quanto a reserva de energia ao longo da semana.
            """
            mockDemoMessages.append(
                AssistantMessage(
                    role: .assistant,
                    text: reply,
                    modelBadge: engineStripLabel
                )
            )
            return
        }

        assistant.send(trimmed, appState: appState)
    }

    private func seedSyntheticMockConversation() {
        let battery = appState.computedSummary?.bodyBattery.left ?? 74
        let sleepDur = appState.rawMetrics?.sleepSummary.formattedTotalAsleep ?? "7h 28m"
        let napGain = appState.computedSummary?.bodyBattery.naps.reduce(0) { $0 + $1.batteryGain } ?? 9
        let napDur = appState.computedSummary?.bodyBattery.naps.first?.formattedDuration ?? "0h 45m"
        let hrvText = appState.rawMetrics?.hrvAverageMs.map { String(format: "%.1f ms", $0) } ?? "62,0 ms"

        mockDemoMessages = [
            AssistantMessage(
                role: .user,
                text: "Por que minha Bateria Corporal está assim hoje?"
            ),
            AssistantMessage(
                role: .assistant,
                text: """
                ⚡️ Recuperação reforçada pelo cochilo

                Você começou o dia com boa base após \(sleepDur) de sono principal e uma VFC (SDNN) média de \(hrvText), dentro da sua faixa de 60 dias.

                O treino matinal drenou parte natural da sua reserva, mas o cochilo de \(napDur) à tarde recuperou +\(napGain) pontos e elevou sua Bateria Corporal para \(battery)%.

                Para encerrar bem o dia, priorize desacelerar 1 hora antes de deitar e manter a hidratação em dia.
                """,
                modelBadge: "VitalPulse IA • Adaptativo"
            )
        ]
    }

    private func modeSymbol(_ mode: ComposerDisplayMode) -> String {
        switch mode {
        case .adaptive: return "sparkles"
        case .local: return "iphone"
        case .cloud: return "cloud"
        }
    }

    private func splitEditorialTitleAndBody(_ text: String) -> (title: String?, body: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return (nil, "") }
        let parts = trimmed.components(separatedBy: "\n\n")
        if parts.count >= 2, parts[0].count <= 72, !parts[0].contains("\n") {
            let cleanTitle = parts[0].replacingOccurrences(of: "**", with: "")
            let rest = parts.dropFirst().joined(separator: "\n\n")
            return (cleanTitle, rest)
        }
        return (nil, trimmed)
    }
}
