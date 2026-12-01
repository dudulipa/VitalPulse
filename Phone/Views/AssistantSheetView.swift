import SwiftUI

/// Chat com o assistente de IA que roda 100% no iPhone (MLX + modelo open source).
struct AssistantSheetView: View {
    @Bindable var appState: AppState
    @Bindable var assistant: HealthAssistant
    @Environment(\.dismiss) private var dismiss
    @State private var draft: String = ""
    @FocusState private var isInputFocused: Bool

    private let suggestions = [
        "Como foi meu sono essa semana?",
        "Por que minha bateria está assim hoje?",
        "Estou pronto para treinar pesado hoje?",
        "Como meu HRV evoluiu no último mês?",
        "Meus treinos estão me sobrecarregando?"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                content
                if assistant.phase == .ready {
                    inputBar
                }
            }
            .background(VitalTheme.Palette.canvasBackground)
            .navigationTitle("Assistente")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !assistant.messages.isEmpty {
                        Button {
                            assistant.clearConversation()
                        } label: {
                            VitalSymbol("trash")
                                .font(Theme.Typography.subheadline)
                        }
                        .accessibilityLabel("Limpar conversa")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar") { dismiss() }
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.accent)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
        .task(id: assistant.selectedModel) {
            if assistant.isSelectedModelDownloaded {
                await assistant.loadModel()
            }
        }
        .onDisappear {
            // Libera ~1–2 GB de RAM quando o chat fecha. A conversa fica guardada.
            assistant.unload()
        }
    }

    // MARK: - Estados

    @ViewBuilder
    private var content: some View {
        switch assistant.phase {
        case .idle:
            if assistant.isSelectedModelDownloaded {
                statusView(title: "Preparando o modelo…", progress: nil)
            } else {
                setupView
            }
        case .downloading(let fraction):
            statusView(
                title: "Baixando \(assistant.selectedModel.title) (\(assistant.selectedModel.approxSize))…",
                progress: fraction
            )
        case .loading:
            statusView(title: "Carregando o modelo na memória…", progress: nil)
        case .failed(let message):
            failedView(message)
        case .ready:
            chatView
        }
    }

    private var setupView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                privacyCard

                Text("Escolha o modelo")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)

                VStack(spacing: Theme.Spacing.xs) {
                    ForEach(LocalModelOption.allCases) { option in
                        modelRow(option)
                    }
                }

                Button {
                    Task { await assistant.loadModel() }
                } label: {
                    Text("Baixar modelo (\(assistant.selectedModel.approxSize))")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.onAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.sm)
                        .background(Theme.Colors.accent, in: Capsule())
                }
                .buttonStyle(.plain)

                Text("O download acontece só uma vez. Use Wi‑Fi e deixe o app aberto até terminar.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .padding(Theme.Spacing.md)
        }
    }

    private var privacyCard: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.sm) {
            VitalSymbol("lock.shield.fill")
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.Colors.accent)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("IA 100% no seu iPhone")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text("O modelo é open source e roda localmente. Seus dados de saúde não saem do aparelho, e funciona sem internet depois do download.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
        }
        .vitalCard()
    }

    private func modelRow(_ option: LocalModelOption) -> some View {
        let isSelected = option == assistant.selectedModel
        return Button {
            assistant.selectedModel = option
        } label: {
            HStack(spacing: Theme.Spacing.sm) {
                VitalSymbol(isSelected ? "largecircle.fill.circle" : "circle")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(isSelected ? Theme.Colors.accent : Theme.Colors.textSecondary)
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    HStack {
                        Text(option.title)
                            .font(Theme.Typography.headline)
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Spacer()
                        Text(option.approxSize)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                    Text(option.detail)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .multilineTextAlignment(.leading)
                }
            }
            .vitalCard(padding: Theme.Spacing.sm)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func statusView(title: String, progress: Double?) -> some View {
        VStack(spacing: Theme.Spacing.md) {
            Spacer()
            if let progress {
                ProgressView(value: progress)
                    .tint(Theme.Colors.accent)
                Text("\(Int((progress * 100).rounded()))%")
                    .font(Theme.Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(Theme.Colors.textSecondary)
            } else {
                ProgressView()
            }
            Text(title)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(Theme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func failedView(_ message: String) -> some View {
        VStack(spacing: Theme.Spacing.md) {
            Spacer()
            VitalSymbol("exclamationmark.triangle.fill")
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.Colors.warningForeground)
            Text(message)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
            Text("Se o app fechar sozinho ao carregar, escolha um modelo menor.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
            HStack(spacing: Theme.Spacing.sm) {
                Button("Tentar de novo") {
                    Task { await assistant.loadModel() }
                }
                Button("Trocar modelo") {
                    assistant.unload()
                    assistant.selectedModel = .qwen3_1_7b
                }
            }
            .font(Theme.Typography.subheadline)
            .foregroundStyle(Theme.Colors.accent)
            Spacer()
        }
        .padding(Theme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Chat

    private var chatView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    if assistant.messages.isEmpty {
                        emptyChat
                    }
                    ForEach(assistant.messages) { message in
                        bubble(message)
                            .id(message.id)
                    }
                    Text("Respostas geradas por IA podem errar. Não substituem orientação médica. Dados de \(appState.formattedSelectedDate).")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                        .padding(.top, Theme.Spacing.xs)
                        .id("footer")
                }
                .padding(Theme.Spacing.md)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: assistant.messages.last?.text) { _, _ in
                proxy.scrollTo("footer", anchor: .bottom)
            }
        }
    }

    private var emptyChat: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Pergunte sobre seus dados")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
            Text("O assistente lê o dia selecionado (\(appState.formattedSelectedDate)) e o seu histórico.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
            FlowLayout {
                ForEach(suggestions, id: \.self) { suggestion in
                    Button {
                        assistant.send(suggestion, appState: appState)
                    } label: {
                        Text(suggestion)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .padding(.horizontal, Theme.Spacing.sm)
                            .padding(.vertical, Theme.Spacing.xs)
                            .background(Theme.Colors.chipInactiveBackground, in: Capsule())
                            .overlay(Capsule().stroke(Theme.Colors.chipInactiveBorder, lineWidth: Theme.Sizes.borderWidth))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.bottom, Theme.Spacing.sm)
    }

    @ViewBuilder
    private func bubble(_ message: AssistantMessage) -> some View {
        let isUser = message.role == .user
        HStack {
            if isUser { Spacer(minLength: Theme.Spacing.xl) }
            Group {
                if message.text.isEmpty && assistant.isGenerating {
                    HStack(spacing: Theme.Spacing.xs) {
                        ProgressView()
                        Text("Lendo seus dados…")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                } else {
                    Text(LocalizedStringKey(message.text))
                        .font(Theme.Typography.body)
                        .foregroundStyle(isUser ? Theme.Colors.onAccent : Theme.Colors.textPrimary)
                        .textSelection(.enabled)
                }
            }
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.vertical, Theme.Spacing.xs)
            .background(
                isUser ? Theme.Colors.accent : Theme.Colors.surface,
                in: RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
            )
            if !isUser { Spacer(minLength: Theme.Spacing.xl) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isUser ? "Você: \(message.text)" : "Assistente: \(message.text)")
    }

    private var inputBar: some View {
        HStack(spacing: Theme.Spacing.xs) {
            TextField("Pergunte sobre sono, HRV, treinos…", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .font(Theme.Typography.body)
                .focused($isInputFocused)
                .submitLabel(.send)
                .onSubmit(sendDraft)
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, Theme.Spacing.xs)
                .vitalLiquidGlass(in: Capsule(), interactive: true)

            Button {
                if assistant.isGenerating {
                    assistant.stopGenerating()
                } else {
                    sendDraft()
                }
            } label: {
                VitalSymbol(assistant.isGenerating ? "stop.fill" : "arrow.up")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.onAccent)
                    .frame(width: Theme.Sizes.iconButtonDiameter, height: Theme.Sizes.iconButtonDiameter)
                    .background(Theme.Colors.accent, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(!assistant.isGenerating && draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel(assistant.isGenerating ? "Parar resposta" : "Enviar pergunta")
        }
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.vertical, Theme.Spacing.xs)
    }

    private func sendDraft() {
        let text = draft
        draft = ""
        assistant.send(text, appState: appState)
    }
}
