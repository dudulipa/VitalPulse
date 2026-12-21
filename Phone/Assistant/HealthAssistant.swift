import Foundation
import Observation
import MLX
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import HuggingFace
import Tokenizers

/// Modelos open source que rodam 100% no iPhone via MLX.
enum LocalModelOption: String, CaseIterable, Identifiable, Sendable {
    case qwen3_1_7b
    case qwen3_4b
    case lfm25_2_6b

    var id: String { rawValue }

    var configuration: ModelConfiguration {
        switch self {
        case .qwen3_1_7b: LLMRegistry.qwen3_1_7b_4bit
        case .qwen3_4b: LLMRegistry.qwen3_4b_4bit
        case .lfm25_2_6b: LLMRegistry.lfm25_2_6b_4bit
        }
    }

    var title: String {
        switch self {
        case .qwen3_1_7b: "Qwen3 1.7B"
        case .qwen3_4b: "Qwen3 4B"
        case .lfm25_2_6b: "LFM2.5 2.6B"
        }
    }

    var localBadgeTitle: String {
        switch self {
        case .qwen3_1_7b: "Qwen 1.7B Local"
        case .qwen3_4b: "Qwen 4B Local"
        case .lfm25_2_6b: "LFM2.5 2.6B Local"
        }
    }

    var detail: String {
        switch self {
        case .qwen3_1_7b: "Leve e rápido. Roda na maioria dos iPhones recentes."
        case .qwen3_4b: "Mais inteligente. Precisa de iPhone com 8 GB de RAM (15 Pro ou mais novo)."
        case .lfm25_2_6b: "Cuidadoso, inventa pouco. Pensa antes de responder (mais lento)."
        }
    }

    var approxSize: String {
        switch self {
        case .qwen3_1_7b: "~1 GB"
        case .qwen3_4b: "~2,3 GB"
        case .lfm25_2_6b: "~1,5 GB"
        }
    }

    /// Qwen3 tem modo "thinking" ligado por padrão; desligamos para responder mais rápido.
    var additionalContext: [String: any Sendable]? {
        switch self {
        case .qwen3_1_7b, .qwen3_4b: ["enable_thinking": false]
        case .lfm25_2_6b: nil
        }
    }
}

struct AssistantMessage: Identifiable, Equatable {
    enum Role { case user, assistant }
    let id = UUID()
    let role: Role
    var text: String
    var modelBadge: String?
    var notice: String?

    init(role: Role, text: String, modelBadge: String? = nil, notice: String? = nil) {
        self.role = role
        self.text = text
        self.modelBadge = modelBadge
        self.notice = notice
    }
}

/// Adaptador do motor local MLX (Qwen 1.7B / Qwen3 4B / LFM2.5) ao protocolo `VitalAgentProvider`.
/// Permite usar o modelo local tanto diretamente quanto como fallback offline da nuvem.
struct LocalMLXAgentProvider: VitalAgentProvider {
    private let runner: @Sendable ([AgentChatMessage], String) async throws -> String
    let displayName: String

    init(
        displayName: String,
        runner: @escaping @Sendable ([AgentChatMessage], String) async throws -> String
    ) {
        self.displayName = displayName
        self.runner = runner
    }

    func send(messages: [AgentChatMessage], systemContext: String) async throws -> String {
        try await runner(messages, systemContext)
    }
}

@Observable
@MainActor
final class HealthAssistant {
    enum Phase: Equatable {
        case idle
        case downloading(Double)
        case loading
        case ready
        case failed(String)
    }

    private static let modelKey = "vitalpulse.assistant.model"
    private static let downloadedKeyPrefix = "vitalpulse.assistant.downloaded."
    private static let settingsKey = "vitalpulse.agent.settings.v1"
    private static let maxHistoryTurns = 6

    private(set) var phase: Phase = .idle
    private(set) var messages: [AssistantMessage] = []
    private(set) var isGenerating = false
    private(set) var lastScope: AssistantContextScope?
    private(set) var hasStoredAPIKey: Bool

    var agentSettings: AgentSettings {
        didSet {
            guard oldValue != agentSettings else { return }
            persistAgentSettings()
        }
    }

    var selectedModel: LocalModelOption {
        didSet {
            guard oldValue != selectedModel else { return }
            defaults.set(selectedModel.rawValue, forKey: Self.modelKey)
            unload()
        }
    }

    private var container: ModelContainer?
    /// Muda a cada `unload()`, para descartar um carregamento que terminou depois do chat fechar.
    private var loadToken = UUID()
    private var generationTask: Task<Void, Never>?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.selectedModel = defaults.string(forKey: Self.modelKey)
            .flatMap(LocalModelOption.init(rawValue:)) ?? .qwen3_1_7b
        self.agentSettings = Self.loadAgentSettings(from: defaults)
        self.hasStoredAPIKey = KeychainHelper.hasAPIKey
    }

    var isSelectedModelDownloaded: Bool {
        defaults.bool(forKey: Self.downloadedKeyPrefix + selectedModel.rawValue)
    }

    var activeProviderBadge: String {
        switch agentSettings.mode {
        case .local: selectedModel.localBadgeTitle
        case .cloud: agentSettings.shortCloudModelBadge
        }
    }

    var isReadyForInput: Bool {
        switch agentSettings.mode {
        case .local: phase == .ready
        case .cloud: hasStoredAPIKey
        }
    }

    // MARK: - Configuração & Keychain

    func saveCloudAPIKey(_ key: String) throws {
        try KeychainHelper.saveAPIKey(key)
        hasStoredAPIKey = KeychainHelper.hasAPIKey
    }

    func clearCloudAPIKey() throws {
        try KeychainHelper.deleteAPIKey()
        hasStoredAPIKey = KeychainHelper.hasAPIKey
    }

    func applyPreset(_ preset: CloudProviderPreset) {
        agentSettings.baseURL = preset.baseURL
        if agentSettings.modelID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            agentSettings.modelID = preset.defaultModelID
        }
    }

    func testCloudConnection(unsavedAPIKey: String? = nil) async -> (success: Bool, message: String) {
        let candidateKey: String
        if let unsaved = unsavedAPIKey?.trimmingCharacters(in: .whitespacesAndNewlines), !unsaved.isEmpty {
            candidateKey = unsaved
        } else {
            candidateKey = KeychainHelper.readAPIKey() ?? ""
        }

        let provider = OpenAICompatibleAgentProvider(
            baseURLString: agentSettings.baseURL,
            apiKey: candidateKey,
            modelID: agentSettings.modelID,
            timeoutInterval: 20
        )

        do {
            let reply = try await provider.testConnection()
            let preview = String(reply.prefix(80))
            return (true, "Conexão OK com \(provider.displayName): \"\(preview)\"")
        } catch {
            return (false, error.localizedDescription)
        }
    }

    // MARK: - Modelo Local (MLX)

    /// Baixa (só na primeira vez) e carrega o modelo local na memória.
    func loadModel() async {
        switch phase {
        case .downloading, .loading, .ready: return
        case .idle, .failed: break
        }

        #if targetEnvironment(simulator)
        phase = .failed("O modelo local só roda em um iPhone de verdade (MLX não funciona no Simulador). Você pode usar o modo Nuvem (API) em Perfil > Assistente IA.")
        return
        #else
        let option = selectedModel
        let token = loadToken
        phase = isSelectedModelDownloaded ? .loading : .downloading(0)

        // Limita o cache de GPU para reduzir o risco de o iOS encerrar o app por memória.
        MLX.Memory.cacheLimit = 32 * 1024 * 1024

        do {
            let progressHandlers = LoadProgressHandlers(download: { [weak self] progress in
                let fraction = progress.fractionCompleted
                Task { @MainActor [weak self] in
                    guard let self, case .downloading = self.phase else { return }
                    self.phase = fraction >= 1 ? .loading : .downloading(fraction)
                }
            })
            let loaded = try await #huggingFaceLoadModelContainer(
                configuration: option.configuration,
                progress: progressHandlers
            )
            guard token == loadToken, option == selectedModel else { return }
            container = loaded
            defaults.set(true, forKey: Self.downloadedKeyPrefix + option.rawValue)
            phase = .ready
        } catch {
            guard token == loadToken else { return }
            phase = .failed("Não consegui carregar o modelo local: \(error.localizedDescription)")
        }
        #endif
    }

    /// Libera a memória do modelo local (os arquivos baixados continuam no aparelho).
    func unload() {
        loadToken = UUID()
        stopGenerating()
        container = nil
        MLX.Memory.clearCache()
        phase = .idle
    }

    func clearConversation() {
        stopGenerating()
        messages.removeAll()
        lastScope = nil
    }

    /// Constrói um `VitalAgentProvider` para o modelo local Qwen (compatível com `FallbackAgentRouter`).
    func makeLocalProvider() -> LocalMLXAgentProvider {
        let option = selectedModel
        return LocalMLXAgentProvider(displayName: option.localBadgeTitle) { [weak self] messages, systemContext in
            guard let self else {
                throw AgentProviderError.localModelUnavailable("Assistente local indisponível.")
            }
            return try await self.runLocalInference(messages: messages, systemContext: systemContext)
        }
    }

    // MARK: - Conversa (Local & Nuvem com Fallback Automático)

    func send(_ rawQuestion: String, appState: AppState) {
        let question = rawQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isGenerating, isReadyForInput else { return }

        let previousTurns = Array(messages.suffix(Self.maxHistoryTurns))
        messages.append(AssistantMessage(role: .user, text: question))
        messages.append(AssistantMessage(role: .assistant, text: "", modelBadge: activeProviderBadge))
        let answerIndex = messages.count - 1
        isGenerating = true

        let mode = agentSettings.mode
        let token = loadToken

        generationTask = Task { [weak self] in
            guard let self else { return }
            defer {
                if token == self.loadToken, !Task.isCancelled { self.isGenerating = false }
            }

            // 1. Monta o contexto biométrico anonimizado com os dados do app (sem coordenadas GPS).
            let scope = HealthContextBuilder.scope(for: question)
            self.lastScope = scope
            let snapshot = await appState.makeAssistantSnapshot()
            let context = HealthContextBuilder.build(snapshot: snapshot, scope: scope)
            let systemContext = HealthContextBuilder.systemInstructions + "\n\nDADOS:\n" + context

            var agentHistory: [AgentChatMessage] = previousTurns
                .filter { !$0.text.isEmpty }
                .map { turn in
                    AgentChatMessage(
                        role: turn.role == .user ? .user : .assistant,
                        content: turn.role == .user ? turn.text : Self.cleaned(turn.text)
                    )
                }
            agentHistory.append(AgentChatMessage(role: .user, content: question))

            switch mode {
            case .cloud:
                await self.sendViaCloudWithOptionalFallback(
                    messages: agentHistory,
                    systemContext: systemContext,
                    answerIndex: answerIndex
                )
            case .local:
                await self.sendViaLocalStreaming(
                    messages: agentHistory,
                    systemContext: systemContext,
                    answerIndex: answerIndex
                )
            }
        }
    }

    private func sendViaCloudWithOptionalFallback(
        messages: [AgentChatMessage],
        systemContext: String,
        answerIndex: Int
    ) async {
        let apiKey = KeychainHelper.readAPIKey() ?? ""
        let cloudProvider = OpenAICompatibleAgentProvider(
            baseURLString: agentSettings.baseURL,
            apiKey: apiKey,
            modelID: agentSettings.modelID
        )
        let localFallback: (any VitalAgentProvider)? = agentSettings.autoFallbackToLocalWhenOffline
            ? makeLocalProvider()
            : nil

        let router = FallbackAgentRouter(
            primary: cloudProvider,
            fallback: localFallback,
            fallbackEnabled: agentSettings.autoFallbackToLocalWhenOffline
        )

        do {
            let response = try await router.send(messages: messages, systemContext: systemContext)
            guard !Task.isCancelled else { return }
            updateAnswer(
                at: answerIndex,
                text: response.text,
                modelBadge: response.providerDisplayName,
                notice: response.fallbackNotice
            )
        } catch {
            guard !Task.isCancelled else { return }
            updateAnswer(
                at: answerIndex,
                text: "Não foi possível responder: \(error.localizedDescription)",
                modelBadge: cloudProvider.displayName,
                notice: nil
            )
        }
    }

    private func sendViaLocalStreaming(
        messages: [AgentChatMessage],
        systemContext: String,
        answerIndex: Int
    ) async {
        guard let container else {
            updateAnswer(
                at: answerIndex,
                text: "Modelo local ainda não carregado. Aguarde ou recarregue o assistente.",
                modelBadge: selectedModel.localBadgeTitle,
                notice: nil
            )
            return
        }

        let chat = Self.buildMLXChat(messages: messages, systemContext: systemContext)
        let session = ChatSession(
            container,
            generateParameters: GenerateParameters(maxTokens: 500, temperature: 0.3, topP: 0.9),
            additionalContext: selectedModel.additionalContext
        )

        do {
            var raw = ""
            for try await chunk in session.streamResponse(to: chat) {
                if Task.isCancelled { break }
                raw += chunk
                updateAnswer(
                    at: answerIndex,
                    text: Self.cleaned(raw),
                    modelBadge: selectedModel.localBadgeTitle,
                    notice: nil
                )
            }
            // Interrompida pela pessoa: a conversa pode até já ter sido limpa.
            guard !Task.isCancelled else { return }
            if Self.cleaned(raw).isEmpty {
                updateAnswer(
                    at: answerIndex,
                    text: "Não consegui gerar uma resposta. Tente perguntar de outro jeito.",
                    modelBadge: selectedModel.localBadgeTitle,
                    notice: nil
                )
            }
        } catch {
            guard !Task.isCancelled else { return }
            updateAnswer(
                at: answerIndex,
                text: "Erro ao gerar a resposta: \(error.localizedDescription)",
                modelBadge: selectedModel.localBadgeTitle,
                notice: nil
            )
        }
    }

    /// Execução local não-streaming usada pelo protocolo `VitalAgentProvider` (ex.: fallback offline da nuvem).
    private func runLocalInference(
        messages: [AgentChatMessage],
        systemContext: String
    ) async throws -> String {
        if container == nil {
            guard isSelectedModelDownloaded else {
                throw AgentProviderError.localModelUnavailable(
                    "Sem conexão com a nuvem e o modelo \(selectedModel.localBadgeTitle) ainda não foi baixado para uso offline."
                )
            }
            await loadModel()
        }

        guard let container else {
            if case .failed(let msg) = phase {
                throw AgentProviderError.localModelUnavailable(msg)
            }
            throw AgentProviderError.localModelUnavailable("Modelo local indisponível no momento.")
        }

        let chat = Self.buildMLXChat(messages: messages, systemContext: systemContext)
        let session = ChatSession(
            container,
            generateParameters: GenerateParameters(maxTokens: 500, temperature: 0.3, topP: 0.9),
            additionalContext: selectedModel.additionalContext
        )

        var raw = ""
        for try await chunk in session.streamResponse(to: chat) {
            try Task.checkCancellation()
            raw += chunk
        }
        let cleaned = Self.cleaned(raw)
        guard !cleaned.isEmpty else {
            throw AgentProviderError.emptyResponse
        }
        return cleaned
    }

    // MARK: - Geração Pontual (Balão do Coach na aba Activity)

    /// `true` quando a configuração ativa consegue gerar um texto curto sem abrir o chat.
    func canGenerateOneShot(allowLoadingLocalModel: Bool) -> Bool {
        guard !isGenerating else { return false }
        switch agentSettings.mode {
        case .cloud:
            return hasStoredAPIKey
        case .local:
            #if targetEnvironment(simulator)
            return false
            #else
            return container != nil || (allowLoadingLocalModel && isSelectedModelDownloaded)
            #endif
        }
    }

    /// Gera um texto curto (ex.: resumo semanal do Coach) com o motor ativo, sem tocar nas mensagens do chat.
    /// No modo local, se o modelo precisou ser carregado só para isso, ele é liberado ao final
    /// quando `releaseLocalModelAfter()` permitir (ex.: chat fechado).
    func generateOneShot(
        prompt: String,
        allowLoadingLocalModel: Bool,
        releaseLocalModelAfter: @MainActor () -> Bool
    ) async throws -> String {
        guard canGenerateOneShot(allowLoadingLocalModel: allowLoadingLocalModel) else {
            throw AgentProviderError.localModelUnavailable("Assistente indisponível no momento.")
        }
        let messages = [AgentChatMessage(role: .user, content: prompt)]
        let systemContext = "Você é um treinador de bem-estar objetivo. Responda em português do Brasil."

        switch agentSettings.mode {
        case .cloud:
            let provider = OpenAICompatibleAgentProvider(
                baseURLString: agentSettings.baseURL,
                apiKey: KeychainHelper.readAPIKey() ?? "",
                modelID: agentSettings.modelID,
                timeoutInterval: 25
            )
            return Self.cleaned(try await provider.send(messages: messages, systemContext: systemContext))
        case .local:
            let wasLoaded = container != nil
            let token = loadToken
            defer {
                if !wasLoaded, token == loadToken, !isGenerating, releaseLocalModelAfter() {
                    unload()
                }
            }
            return try await runLocalInference(messages: messages, systemContext: systemContext)
        }
    }

    /// Abre o chat já com o resumo semanal do Coach como primeira mensagem (contexto para continuar a conversa).
    func seedConversation(withAssistantMessage text: String) {
        clearConversation()
        messages.append(AssistantMessage(role: .assistant, text: text, modelBadge: "Coach IA"))
    }

    private static func buildMLXChat(messages: [AgentChatMessage], systemContext: String) -> [Chat.Message] {
        var chat: [Chat.Message] = [.system(systemContext)]
        for msg in messages {
            switch msg.role {
            case .system: chat.append(.system(msg.content))
            case .user: chat.append(.user(msg.content))
            case .assistant: chat.append(.assistant(msg.content))
            }
        }
        return chat
    }

    func stopGenerating() {
        generationTask?.cancel()
        generationTask = nil
        isGenerating = false
        // Interrompida antes da primeira palavra: não deixa um balão vazio na conversa.
        if let last = messages.last, last.role == .assistant, last.text.isEmpty {
            messages.removeLast()
        }
    }

    private func updateAnswer(at index: Int, text: String, modelBadge: String?, notice: String?) {
        guard messages.indices.contains(index) else { return }
        messages[index].text = text
        if let modelBadge {
            messages[index].modelBadge = modelBadge
        }
        messages[index].notice = notice
    }

    static func cleaned(_ text: String) -> String {
        HealthAssistantTextCleaner.clean(text)
    }

    // MARK: - Persistência de AgentSettings

    private func persistAgentSettings() {
        if let encoded = try? JSONEncoder().encode(agentSettings) {
            defaults.set(encoded, forKey: Self.settingsKey)
        }
    }

    private static func loadAgentSettings(from defaults: UserDefaults) -> AgentSettings {
        guard let data = defaults.data(forKey: Self.settingsKey),
              let decoded = try? JSONDecoder().decode(AgentSettings.self, from: data) else {
            return .default
        }
        return decoded
    }
}
