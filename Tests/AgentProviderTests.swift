import Foundation
import XCTest
@testable import VitalPulse

// MARK: - Mock URLProtocol (Zero Rede no CI)

private final class MockAgentURLProtocol: URLProtocol {
    nonisolated(unsafe) static var requestHandler: ((URLRequest, Data?) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        let bodyData = request.httpBody ?? Self.readBodyStream(request.httpBodyStream)
        do {
            let (response, data) = try handler(request, bodyData)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    private static func readBodyStream(_ stream: InputStream?) -> Data? {
        guard let stream else { return nil }
        stream.open()
        defer { stream.close() }

        var data = Data()
        let bufferSize = 4096
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { buffer.deallocate() }

        while stream.hasBytesAvailable {
            let read = stream.read(buffer, maxLength: bufferSize)
            if read > 0 {
                data.append(buffer, count: read)
            } else {
                break
            }
        }
        return data
    }
}

private struct MockLocalQwenProvider: VitalAgentProvider {
    let displayName: String
    let replyText: String
    let onCall: @Sendable () -> Void

    init(
        displayName: String = "Qwen 1.7B Local",
        replyText: String = "Resposta gerada offline pelo Qwen 1.7B.",
        onCall: @escaping @Sendable () -> Void = {}
    ) {
        self.displayName = displayName
        self.replyText = replyText
        self.onCall = onCall
    }

    func send(messages: [AgentChatMessage], systemContext: String) async throws -> String {
        onCall()
        return replyText
    }
}

private final class CallCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    func increment() {
        lock.lock()
        count += 1
        lock.unlock()
    }

    var value: Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }
}

// MARK: - Suite de Testes

final class AgentProviderTests: XCTestCase {
    private var mockSession: URLSession!
    private var calendar: Calendar!

    override func setUp() {
        super.setUp()
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockAgentURLProtocol.self]
        mockSession = URLSession(configuration: config)
        MockAgentURLProtocol.requestHandler = nil

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar = cal
    }

    override func tearDown() {
        MockAgentURLProtocol.requestHandler = nil
        mockSession.invalidateAndCancel()
        mockSession = nil
        super.tearDown()
    }

    // MARK: - 1. Requisição JSON OpenAI (/chat/completions) e Parsing com URLProtocol Mockado

    func testOpenAICompatibleRequestFormatAndResponseParsing() async throws {
        let capturedURL = Box<URL?>(nil)
        let capturedMethod = Box<String?>(nil)
        let capturedAuth = Box<String?>(nil)
        let capturedContentType = Box<String?>(nil)
        let capturedJSON = Box<[String: Any]?>(nil)

        MockAgentURLProtocol.requestHandler = { request, bodyData in
            capturedURL.set(request.url)
            capturedMethod.set(request.httpMethod)
            capturedAuth.set(request.value(forHTTPHeaderField: "Authorization"))
            capturedContentType.set(request.value(forHTTPHeaderField: "Content-Type"))
            if let bodyData,
               let json = try JSONSerialization.jsonObject(with: bodyData) as? [String: Any] {
                capturedJSON.set(json)
            }

            let responseJSON = """
            {
              "id": "chatcmpl-test",
              "choices": [
                {
                  "index": 0,
                  "message": {
                    "role": "assistant",
                    "content": "<think>avaliando sono e VFC</think>Sua Bateria Corporal está estável após 7h 30m de sono."
                  }
                }
              ]
            }
            """
            let http = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (http, Data(responseJSON.utf8))
        }

        let provider = OpenAICompatibleAgentProvider(
            baseURLString: "https://integrate.api.nvidia.com/v1/",
            apiKey: "test-bearer-token-mock",
            modelID: "nvidia/nemotron-3-ultra-550b-a55b",
            temperature: 0.25,
            maxTokens: 600,
            urlSession: mockSession
        )

        XCTAssertEqual(provider.displayName, "Nemotron 550B")

        let reply = try await provider.send(
            messages: [
                AgentChatMessage(role: .user, content: "Como foi meu sono?")
            ],
            systemContext: "CONTEXTO BIOMÉTRICO DE TESTE"
        )

        // Valida resposta parseada (com remoção de bloco <think>)
        XCTAssertEqual(reply, "Sua Bateria Corporal está estável após 7h 30m de sono.")

        // Valida endpoint, método e cabeçalhos
        XCTAssertEqual(capturedURL.get()?.absoluteString, "https://integrate.api.nvidia.com/v1/chat/completions")
        XCTAssertEqual(capturedMethod.get(), "POST")
        XCTAssertEqual(capturedAuth.get(), "Bearer test-bearer-token-mock")
        XCTAssertEqual(capturedContentType.get(), "application/json")

        // Valida payload JSON padrão OpenAI
        let json = try XCTUnwrap(capturedJSON.get())
        XCTAssertEqual(json["model"] as? String, "nvidia/nemotron-3-ultra-550b-a55b")
        XCTAssertEqual(json["temperature"] as? Double ?? -1, 0.25, accuracy: 0.0001)
        XCTAssertEqual(json["max_tokens"] as? Int, 600)

        let wireMessages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        XCTAssertEqual(wireMessages.count, 2)
        XCTAssertEqual(wireMessages[0]["role"] as? String, "system")
        XCTAssertEqual(wireMessages[0]["content"] as? String, "CONTEXTO BIOMÉTRICO DE TESTE")
        XCTAssertEqual(wireMessages[1]["role"] as? String, "user")
        XCTAssertEqual(wireMessages[1]["content"] as? String, "Como foi meu sono?")
    }

    // MARK: - 2. HealthContextBuilder: "Xh YYm", "VFC (SDNN)" e Zero Coordenadas GPS

    func testHealthContextBuilderFormatsDurationsLabelsHRVAndExcludesGPSCoordinates() {
        let reference = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 9, minute: 0))!
        let workoutStart = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 7, minute: 0))!
        let workoutEnd = workoutStart.addingTimeInterval(45 * 60)

        let workoutWithGPS = RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: workoutStart,
            endDate: workoutEnd,
            durationSeconds: 45 * 60,
            activeEnergyKcal: 438,
            distanceMeters: 6850,
            avgHeartRateBpm: 154,
            maxHeartRateBpm: 179,
            hasGPSRoute: true,
            routePointCount: 2,
            routePoints: [
                RoutePoint(latitude: -23.587412, longitude: -46.657634, altitude: 760.0, timestamp: workoutStart),
                RoutePoint(latitude: -23.591234, longitude: -46.661234, altitude: 762.0, timestamp: workoutEnd)
            ],
            sourceName: "Apple Watch"
        )

        let raw = RawDayMetrics(
            date: reference,
            steps: 7850,
            activeEnergyKcal: 520,
            basalEnergyKcal: 1650,
            restingHeartRateBpm: 54,
            heartRateSummary: .empty,
            heartRateSamples: [],
            sleepHeartRateAvgBpm: 51,
            hrvSamples: [TimedMetricSample(value: 68, date: reference, sourceName: "Apple Watch")],
            sleepSummary: RawSleepSummary(
                totalAsleepMinutes: 450,
                remMinutes: 100,
                coreMinutes: 270,
                deepMinutes: 80,
                unspecifiedMinutes: 0,
                awakeMinutes: 15,
                inBedMinutes: 465,
                bedtimeStart: calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 23, minute: 15)),
                wakeTimeEnd: calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 7, minute: 0)),
                selectedSourceDescription: "Apple Watch",
                rawSampleCount: 20
            ),
            respiratoryRateSummary: MetricRangeSummary(avg: 14.1, min: 13.0, max: 15.0, sampleCount: 18),
            wristTemperatureCelsius: 36.42,
            wristTemperatureDate: reference,
            heartRateRecoveryBpm: 30,
            heartRateRecoveryDate: workoutEnd,
            workouts: [workoutWithGPS],
            recentWorkouts: [workoutWithGPS],
            metricErrors: [:],
            fetchedAt: reference
        )

        let history: [DailyBaselineSample] = (1...7).reversed().map { offset in
            let day = calendar.date(byAdding: .day, value: -offset, to: reference)!
            return DailyBaselineSample(
                dayKey: DayKey.string(for: day, calendar: calendar),
                date: day,
                totalSleepMinutes: 450,
                remMinutes: 95,
                deepMinutes: 75,
                restingHeartRateBpm: 54,
                sleepHeartRateAvgBpm: 51,
                hrvSdnAvgMs: 65,
                respiratoryRateAvg: 14.0,
                wristTemperatureCelsius: 36.4,
                activeEnergyKcal: 500,
                dailyTrainingLoad: 55,
                steps: 8000,
                workoutMinutes: 45,
                workoutCount: 1,
                bodyBatteryLeft: 72,
                stressAverage: 28
            )
        }

        let summary = BiometricPipeline.compute(
            rawMetrics: raw,
            history: history,
            previousDayEndingBattery: 65,
            isMock: false,
            now: reference,
            calendar: calendar
        )
        let journalEntry = DailyJournalEntry(
            dayKey: DayKey.string(for: reference, calendar: calendar),
            selectedTagIDs: ["hydration_ok", "caffeine_late"],
            note: "Energia boa após o treino"
        )

        let context = HealthContextBuilder.build(
            summary: summary,
            last7Days: history,
            goals: .default,
            journalEntry: journalEntry,
            workouts: [workoutWithGPS],
            referenceDate: reference,
            isToday: true,
            isMock: false,
            calendar: calendar
        )

        // Durações obrigatoriamente em "Xh YYm"
        XCTAssertTrue(context.contains("7h 30m"), "Sono deve ser formatado em Xh YYm")
        XCTAssertTrue(context.contains("8h 00m"), "Meta de sono deve ser formatada em Xh YYm")
        XCTAssertTrue(context.contains("0h 45m"), "Duração de treino deve ser formatada em Xh YYm")

        // Rótulo obrigatório VFC (SDNN)
        XCTAssertTrue(context.contains("VFC (SDNN)"), "Contexto deve rotular variabilidade cardíaca como VFC (SDNN)")

        // Dados agregados esperados (Bateria, Fadiga ATL, Journal, Treino resumido)
        XCTAssertTrue(context.contains("BATERIA CORPORAL:"))
        XCTAssertTrue(context.contains("FADIGA:"))
        XCTAssertTrue(context.contains("Hidratação em dia"))
        XCTAssertTrue(context.contains("Cafeína tarde"))
        XCTAssertTrue(context.contains("Corrida"))
        XCTAssertTrue(context.contains("6.8 km") || context.contains("6.9 km"))

        // PRIVACIDADE CRÍTICA: zero coordenadas GPS no contexto enviado ao LLM
        XCTAssertFalse(context.contains("-23.587"))
        XCTAssertFalse(context.contains("-46.657"))
        XCTAssertFalse(context.contains("-23.591"))
        XCTAssertFalse(context.contains("-46.661"))
        XCTAssertFalse(context.lowercased().contains("latitude"))
        XCTAssertFalse(context.lowercased().contains("longitude"))

        // Instruções do sistema devem reforçar português do Brasil e não-diagnóstico médico
        XCTAssertTrue(HealthContextBuilder.systemInstructions.contains("português do Brasil"))
        XCTAssertTrue(HealthContextBuilder.systemInstructions.contains("diagnóstico médico"))
    }

    // MARK: - 3. Fallback Automático para Provedor Local em Falha de Rede/Timeout

    func testFallbackRouterRedirectsToLocalQwenOnOfflineNetworkFailure() async throws {
        MockAgentURLProtocol.requestHandler = { _, _ in
            throw URLError(.notConnectedToInternet)
        }

        let remoteProvider = OpenAICompatibleAgentProvider(
            baseURLString: "https://openrouter.ai/api/v1",
            apiKey: "or-unit-test-token",
            modelID: "nvidia/nemotron-3-ultra-550b-a55b",
            urlSession: mockSession
        )

        let localCalls = CallCounter()
        let localProvider = MockLocalQwenProvider(
            displayName: "Qwen 1.7B Local",
            replyText: "Sem internet, mas com base nos seus dados locais seu sono está dentro do normal."
        ) {
            localCalls.increment()
        }

        let router = FallbackAgentRouter(
            primary: remoteProvider,
            fallback: localProvider,
            fallbackEnabled: true
        )

        let response = try await router.send(
            messages: [AgentChatMessage(role: .user, content: "Como estou hoje?")],
            systemContext: "DADOS"
        )

        XCTAssertEqual(localCalls.value, 1, "Provedor local deve ser acionado no fallback offline")
        XCTAssertTrue(response.usedOfflineFallback)
        XCTAssertEqual(response.providerDisplayName, "Qwen 1.7B Local")
        XCTAssertEqual(response.text, "Sem internet, mas com base nos seus dados locais seu sono está dentro do normal.")
        XCTAssertNotNil(response.fallbackNotice)
        XCTAssertTrue(response.fallbackNotice?.contains("Qwen 1.7B Local") == true)
    }

    func testFallbackRouterDoesNotTriggerFallbackOnHTTPUnauthorizedError() async {
        MockAgentURLProtocol.requestHandler = { request, _ in
            let body = #"{"error":{"message":"Invalid API key"}}"#
            let http = HTTPURLResponse(
                url: request.url!,
                statusCode: 401,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (http, Data(body.utf8))
        }

        let remoteProvider = OpenAICompatibleAgentProvider(
            baseURLString: "https://integrate.api.nvidia.com/v1",
            apiKey: "bad-key",
            modelID: "nvidia/nemotron-3-ultra-550b-a55b",
            urlSession: mockSession
        )

        let localCalls = CallCounter()
        let localProvider = MockLocalQwenProvider { localCalls.increment() }

        let router = FallbackAgentRouter(
            primary: remoteProvider,
            fallback: localProvider,
            fallbackEnabled: true
        )

        do {
            _ = try await router.send(
                messages: [AgentChatMessage(role: .user, content: "Oi")],
                systemContext: "DADOS"
            )
            XCTFail("Era esperado erro HTTP 401 sem acionar fallback offline")
        } catch let error as AgentProviderError {
            XCTAssertEqual(error, .httpError(statusCode: 401, message: "Invalid API key"))
            XCTAssertEqual(localCalls.value, 0, "Erro de autenticação HTTP 401 não deve acionar fallback offline")
        } catch {
            XCTFail("Erro inesperado: \(error)")
        }
    }
}

private final class Box<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: T

    init(_ value: T) {
        self.value = value
    }

    func set(_ newValue: T) {
        lock.lock()
        value = newValue
        lock.unlock()
    }

    func get() -> T {
        lock.lock()
        defer { lock.unlock() }
        return value
    }
}
