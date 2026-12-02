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
        case .qwen3_1_7b: return LLMRegistry.qwen3_1_7b_4bit
        case .qwen3_4b: return LLMRegistry.qwen3_4b_4bit
        case .lfm25_2_6b: return LLMRegistry.lfm25_2_6b_4bit
        }
    }

    var title: String {
        switch self {
        case .qwen3_1_7b: return "Qwen3 1.7B"
        case .qwen3_4b: return "Qwen3 4B"
        case .lfm25_2_6b: return "LFM2.5 2.6B"
        }
    }

    var detail: String {
        switch self {
        case .qwen3_1_7b: return "Leve e rápido. Roda na maioria dos iPhones recentes."
        case .qwen3_4b: return "Mais inteligente. Precisa de iPhone com 8 GB de RAM (15 Pro ou mais novo)."
        case .lfm25_2_6b: return "Cuidadoso, inventa pouco. Pensa antes de responder (mais lento)."
        }
    }

    var approxSize: String {
        switch self {
        case .qwen3_1_7b: return "~1 GB"
        case .qwen3_4b: return "~2,3 GB"
        case .lfm25_2_6b: return "~1,5 GB"
        }
    }

    /// Qwen3 tem modo "thinking" ligado por padrão; desligamos para responder mais rápido.
    var additionalContext: [String: any Sendable]? {
        switch self {
        case .qwen3_1_7b, .qwen3_4b: return ["enable_thinking": false]
        case .lfm25_2_6b: return nil
        }
    }
}

struct AssistantMessage: Identifiable, Equatable {
    enum Role { case user, assistant }
    let id = UUID()
    let role: Role
    var text: String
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
    private static let maxHistoryTurns = 6

    private(set) var phase: Phase = .idle
    private(set) var messages: [AssistantMessage] = []
    private(set) var isGenerating = false
    private(set) var lastScope: AssistantContextScope?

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
    }

    var isSelectedModelDownloaded: Bool {
        defaults.bool(forKey: Self.downloadedKeyPrefix + selectedModel.rawValue)
    }

    // MARK: - Modelo

    /// Baixa (só na primeira vez) e carrega o modelo na memória.
    func loadModel() async {
        switch phase {
        case .downloading, .loading, .ready: return
        case .idle, .failed: break
        }

        #if targetEnvironment(simulator)
        phase = .failed("O modelo local só roda em um iPhone de verdade (MLX não funciona no Simulador).")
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
            phase = .failed("Não consegui carregar o modelo: \(error.localizedDescription)")
        }
        #endif
    }

    /// Libera a memória do modelo (os arquivos baixados continuam no aparelho).
    func unload() {
        loadToken = UUID()
        generationTask?.cancel()
        generationTask = nil
        container = nil
        isGenerating = false
        MLX.Memory.clearCache()
        phase = .idle
    }

    func clearConversation() {
        stopGenerating()
        messages.removeAll()
        lastScope = nil
    }

    // MARK: - Conversa

    func send(_ rawQuestion: String, appState: AppState) {
        let question = rawQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isGenerating, phase == .ready, let container else { return }

        let previousTurns = Array(messages.suffix(Self.maxHistoryTurns))
        messages.append(AssistantMessage(role: .user, text: question))
        messages.append(AssistantMessage(role: .assistant, text: ""))
        let answerIndex = messages.count - 1
        isGenerating = true

        let option = selectedModel
        let token = loadToken
        generationTask = Task { [weak self] in
            guard let self else { return }
            defer {
                if token == self.loadToken, !Task.isCancelled { self.isGenerating = false }
            }

            // 1. Monta o contexto com os dados do app (sem IA).
            let scope = HealthContextBuilder.scope(for: question)
            self.lastScope = scope
            let snapshot = await appState.makeAssistantSnapshot()
            let context = HealthContextBuilder.build(snapshot: snapshot, scope: scope)

            // 2. Conversa = instruções + dados + turnos anteriores + pergunta.
            var chat: [Chat.Message] = [
                .system(HealthContextBuilder.systemInstructions + "\n\nDADOS:\n" + context)
            ]
            for turn in previousTurns where !turn.text.isEmpty {
                chat.append(turn.role == .user ? .user(turn.text) : .assistant(Self.cleaned(turn.text)))
            }
            chat.append(.user(question))

            let session = ChatSession(
                container,
                generateParameters: GenerateParameters(maxTokens: 500, temperature: 0.3, topP: 0.9),
                additionalContext: option.additionalContext
            )

            // 3. Gera a resposta em streaming.
            do {
                var raw = ""
                for try await chunk in session.streamResponse(to: chat) {
                    if Task.isCancelled { break }
                    raw += chunk
                    self.updateAnswer(at: answerIndex, with: Self.cleaned(raw))
                }
                if Self.cleaned(raw).isEmpty {
                    self.updateAnswer(at: answerIndex, with: "Não consegui gerar uma resposta. Tente perguntar de outro jeito.")
                }
            } catch {
                self.updateAnswer(at: answerIndex, with: "Erro ao gerar a resposta: \(error.localizedDescription)")
            }
        }
    }

    func stopGenerating() {
        generationTask?.cancel()
        generationTask = nil
        isGenerating = false
    }

    private func updateAnswer(at index: Int, with text: String) {
        guard messages.indices.contains(index) else { return }
        messages[index].text = text
    }

    static func cleaned(_ text: String) -> String {
        HealthAssistantTextCleaner.clean(text)
    }
}
