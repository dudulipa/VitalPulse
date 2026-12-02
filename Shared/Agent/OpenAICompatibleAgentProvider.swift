import Foundation

/// Provedor remoto compatível com a API OpenAI (`POST <baseURL>/chat/completions`),
/// suportando NVIDIA NIM, OpenRouter e qualquer endpoint OpenAI-compatible.
struct OpenAICompatibleAgentProvider: VitalAgentProvider {
    let baseURLString: String
    let apiKey: String
    let modelID: String
    let temperature: Double
    let maxTokens: Int
    let timeoutInterval: TimeInterval
    let urlSession: URLSession

    init(
        baseURLString: String,
        apiKey: String,
        modelID: String,
        temperature: Double = 0.3,
        maxTokens: Int = 700,
        timeoutInterval: TimeInterval = 35,
        urlSession: URLSession = .shared
    ) {
        self.baseURLString = baseURLString
        self.apiKey = apiKey
        self.modelID = modelID
        self.temperature = temperature
        self.maxTokens = maxTokens
        self.timeoutInterval = timeoutInterval
        self.urlSession = urlSession
    }

    var displayName: String {
        AgentSettings.formatModelBadge(for: modelID)
    }

    func send(messages: [AgentChatMessage], systemContext: String) async throws -> String {
        let request = try buildRequest(
            messages: messages,
            systemContext: systemContext,
            maxTokensOverride: nil
        )
        return try await execute(request)
    }

    /// Ping rápido para validar endpoint, modelo e chave de API a partir da tela de Perfil.
    func testConnection() async throws -> String {
        let ping = [AgentChatMessage(role: .user, content: "Responda apenas: OK")]
        let request = try buildRequest(
            messages: ping,
            systemContext: "Você é um verificador de conectividade. Responda apenas OK.",
            maxTokensOverride: 16
        )
        return try await execute(request)
    }

    // MARK: - Construção da Requisição

    func buildRequest(
        messages: [AgentChatMessage],
        systemContext: String,
        maxTokensOverride: Int?
    ) throws -> URLRequest {
        let cleanKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else {
            throw AgentProviderError.missingAPIKey
        }

        let endpointURL = try Self.chatCompletionsURL(from: baseURLString)

        var wireMessages: [WireMessage] = []
        let trimmedSystem = systemContext.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSystem.isEmpty {
            wireMessages.append(WireMessage(role: AgentChatRole.system.rawValue, content: trimmedSystem))
        }
        for message in messages where !message.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            wireMessages.append(WireMessage(role: message.role.rawValue, content: message.content))
        }

        let payload = ChatCompletionsPayload(
            model: modelID.trimmingCharacters(in: .whitespacesAndNewlines),
            messages: wireMessages,
            temperature: temperature,
            maxTokens: maxTokensOverride ?? maxTokens
        )

        var request = URLRequest(url: endpointURL, timeoutInterval: timeoutInterval)
        request.httpMethod = "POST"
        request.setValue("Bearer \(cleanKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(payload)
        return request
    }

    static func chatCompletionsURL(from rawBaseURL: String) throws -> URL {
        let trimmed = rawBaseURL
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        guard !trimmed.isEmpty,
              let base = URL(string: trimmed),
              let scheme = base.scheme?.lowercased(),
              (scheme == "https" || scheme == "http"),
              base.host != nil else {
            throw AgentProviderError.invalidBaseURL(rawBaseURL)
        }

        if trimmed.lowercased().hasSuffix("/chat/completions") {
            return base
        }
        return base.appendingPathComponent("chat").appendingPathComponent("completions")
    }

    // MARK: - Execução & Parsing

    private func execute(_ request: URLRequest) async throws -> String {
        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await urlSession.data(for: request)
        } catch let urlError as URLError {
            if urlError.code == .timedOut {
                throw AgentProviderError.timeout
            }
            if FallbackAgentRouter.shouldTriggerOfflineFallback(for: urlError) {
                throw AgentProviderError.networkUnavailable(urlError.localizedDescription)
            }
            throw AgentProviderError.networkUnavailable(urlError.localizedDescription)
        } catch {
            throw AgentProviderError.networkUnavailable(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AgentProviderError.decodingFailed("Resposta sem cabeçalho HTTP.")
        }

        guard (200..<300).contains(http.statusCode) else {
            let apiMessage = Self.extractErrorMessage(from: data)
                ?? HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
            throw AgentProviderError.httpError(statusCode: http.statusCode, message: apiMessage)
        }

        let decoded: ChatCompletionsResponse
        do {
            decoded = try JSONDecoder().decode(ChatCompletionsResponse.self, from: data)
        } catch {
            throw AgentProviderError.decodingFailed(error.localizedDescription)
        }

        guard let content = decoded.choices.first?.message.content else {
            throw AgentProviderError.emptyResponse
        }

        let cleaned = HealthAssistantTextCleaner.clean(content)
        guard !cleaned.isEmpty else {
            throw AgentProviderError.emptyResponse
        }
        return cleaned
    }

    private static func extractErrorMessage(from data: Data) -> String? {
        if let envelope = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data),
           let msg = envelope.error?.message?.trimmingCharacters(in: .whitespacesAndNewlines),
           !msg.isEmpty {
            return msg
        }
        if let raw = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
           !raw.isEmpty {
            return String(raw.prefix(220))
        }
        return nil
    }

    // MARK: - Wire Models (OpenAI-compatible)

    private struct WireMessage: Encodable {
        let role: String
        let content: String
    }

    private struct ChatCompletionsPayload: Encodable {
        let model: String
        let messages: [WireMessage]
        let temperature: Double
        let maxTokens: Int

        enum CodingKeys: String, CodingKey {
            case model
            case messages
            case temperature
            case maxTokens = "max_tokens"
        }
    }

    private struct ChatCompletionsResponse: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable {
                let role: String?
                let content: String?
            }
            let message: Message
        }
        let choices: [Choice]
    }

    private struct APIErrorEnvelope: Decodable {
        struct ErrorDetail: Decodable {
            let message: String?
        }
        let error: ErrorDetail?
    }
}
