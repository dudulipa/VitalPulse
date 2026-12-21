import Foundation

// MARK: - Mensagens & Provedor Base

enum AgentChatRole: String, Codable, Sendable, Equatable {
    case system
    case user
    case assistant
}

struct AgentChatMessage: Codable, Sendable, Equatable, Identifiable {
    let id: UUID
    let role: AgentChatRole
    let content: String

    init(id: UUID = UUID(), role: AgentChatRole, content: String) {
        self.id = id
        self.role = role
        self.content = content
    }
}

protocol VitalAgentProvider: Sendable {
    var displayName: String { get }
    func send(messages: [AgentChatMessage], systemContext: String) async throws -> String
}

// MARK: - Erros & Resposta Roteada

enum AgentProviderError: Error, LocalizedError, Sendable, Equatable {
    case missingAPIKey
    case invalidBaseURL(String)
    case networkUnavailable(String)
    case timeout
    case httpError(statusCode: Int, message: String)
    case decodingFailed(String)
    case emptyResponse
    case localModelUnavailable(String)

    var isConnectivityOrTimeoutFailure: Bool {
        switch self {
        case .networkUnavailable, .timeout:
            true
        case .missingAPIKey, .invalidBaseURL, .httpError, .decodingFailed, .emptyResponse, .localModelUnavailable:
            false
        }
    }

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "Nenhuma API Key configurada no Keychain. Adicione sua chave em Perfil > Assistente IA."
        case .invalidBaseURL(let url):
            "URL base inválida (use um endereço https://): \(url)"
        case .networkUnavailable(let detail):
            "Sem conexão com a internet: \(detail)"
        case .timeout:
            "A requisição para a API excedeu o tempo limite."
        case .httpError(let statusCode, let message):
            "Erro HTTP \(statusCode): \(message)"
        case .decodingFailed(let detail):
            "Não foi possível interpretar a resposta da API: \(detail)"
        case .emptyResponse:
            "O modelo retornou uma resposta vazia."
        case .localModelUnavailable(let detail):
            detail
        }
    }
}

struct AgentResponse: Sendable, Equatable {
    let text: String
    let providerDisplayName: String
    let usedOfflineFallback: Bool
    let fallbackNotice: String?
}

/// Roteador puro que tenta o provedor principal e, se configurado, faz fallback automático
/// para o provedor local (Qwen 1.7B) exclusivamente em falhas de rede ou timeout.
struct FallbackAgentRouter: Sendable {
    let primary: any VitalAgentProvider
    let fallback: (any VitalAgentProvider)?
    let fallbackEnabled: Bool

    init(
        primary: any VitalAgentProvider,
        fallback: (any VitalAgentProvider)? = nil,
        fallbackEnabled: Bool = false
    ) {
        self.primary = primary
        self.fallback = fallback
        self.fallbackEnabled = fallbackEnabled
    }

    func send(messages: [AgentChatMessage], systemContext: String) async throws -> AgentResponse {
        do {
            let raw = try await primary.send(messages: messages, systemContext: systemContext)
            let cleaned = HealthAssistantTextCleaner.clean(raw)
            guard !cleaned.isEmpty else { throw AgentProviderError.emptyResponse }
            return AgentResponse(
                text: cleaned,
                providerDisplayName: primary.displayName,
                usedOfflineFallback: false,
                fallbackNotice: nil
            )
        } catch {
            guard fallbackEnabled,
                  let fallback,
                  Self.shouldTriggerOfflineFallback(for: error) else {
                throw error
            }

            let rawFallback = try await fallback.send(messages: messages, systemContext: systemContext)
            let cleanedFallback = HealthAssistantTextCleaner.clean(rawFallback)
            guard !cleanedFallback.isEmpty else { throw AgentProviderError.emptyResponse }

            return AgentResponse(
                text: cleanedFallback,
                providerDisplayName: fallback.displayName,
                usedOfflineFallback: true,
                fallbackNotice: "Sem internet — respondido offline por \(fallback.displayName)."
            )
        }
    }

    static func shouldTriggerOfflineFallback(for error: Error) -> Bool {
        if let providerError = error as? AgentProviderError {
            return providerError.isConnectivityOrTimeoutFailure
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet,
                 .networkConnectionLost,
                 .timedOut,
                 .cannotFindHost,
                 .cannotConnectToHost,
                 .dnsLookupFailed,
                 .dataNotAllowed,
                 .internationalRoamingOff:
                return true
            default:
                return false
            }
        }
        return false
    }
}

// MARK: - Configuração Persistente do Agente (sem segredos)

enum AgentMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case local
    case cloud

    var id: String { rawValue }

    var title: String {
        switch self {
        case .local: "Local (Qwen 1.7B)"
        case .cloud: "Nuvem (API)"
        }
    }
}

enum CloudProviderPreset: String, CaseIterable, Identifiable, Sendable {
    case nvidiaNIM
    case openRouter

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nvidiaNIM: "NVIDIA NIM"
        case .openRouter: "OpenRouter"
        }
    }

    var baseURL: String {
        switch self {
        case .nvidiaNIM: "https://integrate.api.nvidia.com/v1"
        case .openRouter: "https://openrouter.ai/api/v1"
        }
    }

    var defaultModelID: String {
        "nvidia/nemotron-3-ultra-550b-a55b"
    }
}

struct AgentSettings: Codable, Equatable, Sendable {
    var mode: AgentMode
    var baseURL: String
    var modelID: String
    var autoFallbackToLocalWhenOffline: Bool

    static let `default` = AgentSettings(
        mode: .local,
        baseURL: CloudProviderPreset.nvidiaNIM.baseURL,
        modelID: CloudProviderPreset.nvidiaNIM.defaultModelID,
        autoFallbackToLocalWhenOffline: true
    )

    var activePreset: CloudProviderPreset? {
        let normalized = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .lowercased()
        return CloudProviderPreset.allCases.first { preset in
            preset.baseURL.lowercased() == normalized
        }
    }

    var shortCloudModelBadge: String {
        Self.formatModelBadge(for: modelID)
    }

    static func formatModelBadge(for rawModelID: String) -> String {
        let trimmed = rawModelID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Nuvem API" }
        let leaf = trimmed.split(separator: "/").last.map(String.init) ?? trimmed
        let lower = leaf.lowercased()

        if lower.contains("nemotron"), lower.contains("550b") {
            return "Nemotron 550B"
        }

        let tokens = leaf.split(whereSeparator: { $0 == "-" || $0 == "_" }).map(String.init)
        guard let first = tokens.first else { return leaf }
        let name = first.prefix(1).uppercased() + first.dropFirst()
        if let sizeToken = tokens.first(where: { token in
            let t = token.lowercased()
            return t.hasSuffix("b") && t.dropLast().allSatisfy { $0.isNumber || $0 == "." }
        }) {
            return "\(name) \(sizeToken.uppercased())"
        }
        return tokens.prefix(2).map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }
}
