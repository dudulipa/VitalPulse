import Foundation
import os
import SwiftUI
import WatchConnectivity
import WatchKit

/// Telas e destinos determinísticos de lançamento para captura no CI (`-watchScreen <valor>`).
enum WatchScreen: String, CaseIterable, Hashable, Identifiable, Sendable {
    case dashboard
    case monitor
    case historySleep = "history_sleep"
    case stressDetail = "stress_detail"
    case checkin
    case batteryDetail = "battery_detail"

    var id: String { rawValue }

    static func parse(from arguments: [String]) -> WatchScreen? {
        if let flagIndex = arguments.firstIndex(of: "-watchScreen") {
            let valueIndex = arguments.index(after: flagIndex)
            if valueIndex < arguments.endIndex {
                let raw = arguments[valueIndex].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if let parsed = WatchScreen(rawValue: raw) {
                    return parsed
                }
            }
        }
        // Fallback legado para `-watchPage`
        if let flagIndex = arguments.firstIndex(of: "-watchPage") {
            let valueIndex = arguments.index(after: flagIndex)
            if valueIndex < arguments.endIndex {
                switch arguments[valueIndex].trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
                case "battery": return .dashboard
                case "vitals": return .monitor
                case "stress": return .stressDetail
                case "checkin": return .checkin
                default: break
                }
            }
        }
        return nil
    }
}

enum WatchSyncState: Equatable, Sendable {
    case idle
    case syncing
    case success
    case unreachable
    case failed(String)

    var message: String? {
        switch self {
        case .idle: return nil
        case .syncing: return "Sincronizando…"
        case .success: return "Atualizado"
        case .unreachable: return "iPhone fora de alcance. Mostrando o último dado salvo."
        case .failed(let reason): return reason
        }
    }
}

/// Estado de entrega do último check-in salvo no pulso.
enum WatchCheckInDelivery: Equatable, Sendable {
    case idle
    case sending
    /// Enfileirado no `transferUserInfo` (entrega FIFO do sistema ao reconectar).
    case queued
    case delivered
    case failed(String)

    var message: String? {
        switch self {
        case .idle: return nil
        case .sending: return "Enviando ao iPhone…"
        case .queued: return "Na fila para o iPhone"
        case .delivered: return "Salvo no Diário do iPhone"
        case .failed(let reason): return reason
        }
    }
}

/// Último snapshot recebido + horário de recebimento, persistido para abertura instantânea.
struct WatchSnapshotCacheEnvelope: Codable, Equatable {
    let snapshot: WatchSyncSnapshot
    let receivedAt: Date
}

/// Lado watchOS da ponte WatchConnectivity (Fases B1/B2).
///
/// O `WCSession` é a fonte autoritativa de dados no pulso: o iPhone roda os motores v3
/// e envia o `WatchSyncSnapshot`. O check-in do pulso volta ao iPhone por `sendMessage`
/// (alcançável) ou `transferUserInfo` (fila FIFO do sistema). Singleton retido na raiz do app.
@MainActor
final class WatchSyncManager: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchSyncManager()

    @Published private(set) var snapshot: WatchSyncSnapshot?
    @Published private(set) var lastSyncedAt: Date?
    @Published private(set) var isReachable = false
    @Published private(set) var syncState: WatchSyncState = .idle
    @Published private(set) var checkInDelivery: WatchCheckInDelivery = .idle
    /// Check-in salvo no pulso ainda sem confirmação do iPhone.
    @Published private(set) var pendingCheckIn: WatchCheckInPayload?

    let isMockMode: Bool
    let initialScreen: WatchScreen
    /// `-watchInitialPage <0...4>`: página inicial da Digital Crown (Hero, Stress, Saúde 1/2, Saúde 2/2, 24h).
    let initialPage: Int
    let mockEdgeState: WatchMockEdgeState
    /// `-watchDynamicType <tamanho>` (apenas `-useMockData`): Dynamic Type determinístico no CI.
    let mockDynamicTypeSize: DynamicTypeSize?
    private let cacheURL: URL
    private let pendingCheckInURL: URL
    private var resetStateTask: Task<Void, Never>?
    private var resetDeliveryTask: Task<Void, Never>?
    private var sendTimeoutTask: Task<Void, Never>?
    private var transferOnActivation = false

    /// Tempo máximo do `sendMessage` antes do fallback para a fila `transferUserInfo`.
    static let sendMessageTimeoutSeconds: UInt64 = 8
    /// "Atualizar" nunca gira para sempre: sem resposta do iPhone neste prazo, encerra com aviso.
    static let refreshTimeoutSeconds: UInt64 = 12
    /// Snapshot gerado há mais que isto (ou de outro dia) é atualizado sozinho ao abrir o app.
    /// Maior que o reenvio periódico do iPhone (`PhoneWatchSyncManager.republishInterval`).
    static let staleSnapshotAge: TimeInterval = 15 * 60
    private var refreshTimeoutTask: Task<Void, Never>?

    static var defaultCacheURL: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return caches
            .appendingPathComponent("VitalPulseWatchSync", isDirectory: true)
            .appendingPathComponent("watch-last-snapshot.json")
    }

    /// `true` quando o iPhone sincronizou o tema 8-Bit (ou `-appTheme eightBit` em `-useMockData`).
    var isEightBitTheme: Bool {
        snapshot?.isEightBitTheme ?? false
    }

    /// `true` quando o iPhone sincronizou o tema Pit Wall F1 (ou `-appTheme pitWall` em `-useMockData`).
    var isPitWallTheme: Bool {
        snapshot?.isPitWallTheme ?? false
    }

    /// `true` quando o iPhone sincronizou o tema Solarpunk Bio-Lab (ou `-appTheme solarpunk` em `-useMockData`).
    var isSolarpunkTheme: Bool {
        snapshot?.isSolarpunkTheme ?? false
    }

    /// `true` quando o iPhone sincronizou o tema Art Déco 1920 (ou `-appTheme artDeco` em `-useMockData`).
    var isArtDecoTheme: Bool {
        snapshot?.isArtDecoTheme ?? false
    }

    /// `true` quando o iPhone sincronizou o tema Califórnia Surf 70 (ou `-appTheme californiaSurf` em `-useMockData`).
    var isCaliforniaSurfTheme: Bool {
        snapshot?.isCaliforniaSurfTheme ?? false
    }

    /// Tema visual ativo no Apple Watch (Clássico, 8-Bit, Pit Wall F1, Solarpunk Bio-Lab ou Art Déco 1920 Dress Watch 42mm).
    var activeVisualTheme: WatchVisualTheme {
        if isEightBitTheme { return .eightBit }
        if isPitWallTheme { return .pitWall }
        if isSolarpunkTheme { return .solarpunk }
        if isArtDecoTheme { return .artDeco }
        if isCaliforniaSurfTheme { return .californiaSurf }
        return .classic
    }

    /// Mostra o selo de iPhone fora de alcance (real ou simulado em `-watchMockEdgeState disconnected`).
    var isPhoneOffline: Bool {
        if isMockMode { return mockEdgeState == .disconnected }
        return !isReachable
    }

    init(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        cacheURL: URL? = nil,
        activateSession: Bool = true,
        now: Date = Date()
    ) {
        let mockMode = arguments.contains("-useMockData")
        self.isMockMode = mockMode
        self.initialScreen = WatchScreen.parse(from: arguments) ?? .dashboard
        self.initialPage = Self.parseInitialPage(from: arguments)
        self.mockEdgeState = mockMode ? WatchMockEdgeState.parse(from: arguments) : .standard
        self.mockDynamicTypeSize = mockMode ? Self.parseDynamicTypeSize(from: arguments) : nil
        let resolvedCacheURL = cacheURL ?? Self.defaultCacheURL
        self.cacheURL = resolvedCacheURL
        self.pendingCheckInURL = resolvedCacheURL
            .deletingLastPathComponent()
            .appendingPathComponent(resolvedCacheURL.deletingPathExtension().lastPathComponent + "-pending-checkin.json")
        super.init()

        if isMockMode {
            // Screenshots determinísticos do CI: zero dados reais, zero WCSession.
            let mockThemeRaw = Self.parseMockTheme(from: arguments)
            snapshot = WatchSyncSnapshot.mockSample(
                for: now,
                edgeState: mockEdgeState,
                themeAccentModeRaw: mockThemeRaw
            )
            // `-watchMockBattery 11` / `-watchMockStress 84`: extremos determinísticos para os prints do CI.
            if let level = Self.parseMockInt("-watchMockBattery", from: arguments) {
                snapshot?.batteryLevel = min(max(level, 0), 100)
            }
            if let stress = Self.parseMockInt("-watchMockStress", from: arguments) {
                let value = min(max(stress, 0), 100)
                snapshot?.currentStress = value
                snapshot?.highestStress = max(snapshot?.highestStress ?? value, value)
            }
            lastSyncedAt = snapshot == nil
                ? nil
                : now.addingTimeInterval(-Double(mockEdgeState.mockMinutesSinceSync) * 60)
            isReachable = mockEdgeState != .disconnected && mockEdgeState != .waiting
            if mockEdgeState == .disconnected {
                // Demonstra o selo de um check-in salvo offline aguardando o iPhone.
                checkInDelivery = .queued
            }
            return
        }

        // Cold start < 100 ms: JSON pequeno (< 32 KB) lido de forma síncrona do cachesDirectory.
        loadCachedSnapshot()
        loadPendingCheckIn()
        if activateSession {
            activateSessionIfPossible()
        }
    }

    nonisolated static func parseMockTheme(from arguments: [String]) -> String? {
        guard let flagIndex = arguments.firstIndex(of: "-appTheme") else { return nil }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else { return nil }
        let raw = arguments[valueIndex].trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? nil : raw
    }

    nonisolated static func parseInitialPage(from arguments: [String]) -> Int {
        guard let flagIndex = arguments.firstIndex(of: "-watchInitialPage") else { return 0 }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex, let page = Int(arguments[valueIndex]) else { return 0 }
        return min(max(page, 0), 4)
    }

    nonisolated static func parseMockInt(_ flag: String, from arguments: [String]) -> Int? {
        guard let flagIndex = arguments.firstIndex(of: flag) else { return nil }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else { return nil }
        return Int(arguments[valueIndex])
    }

    nonisolated static func parseDynamicTypeSize(from arguments: [String]) -> DynamicTypeSize? {
        guard let flagIndex = arguments.firstIndex(of: "-watchDynamicType") else { return nil }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else { return nil }
        switch arguments[valueIndex].lowercased() {
        case "large": return .large
        case "xlarge": return .xLarge
        case "xxlarge": return .xxLarge
        case "xxxlarge": return .xxxLarge
        case "accessibility1": return .accessibility1
        case "accessibility2": return .accessibility2
        case "accessibility3": return .accessibility3
        default: return nil
        }
    }

    // MARK: - Cache local

    private func loadCachedSnapshot() {
        // Sem arquivo = primeira abertura; arquivo ilegível vai para o log e o relógio aguarda o iPhone.
        guard FileManager.default.fileExists(atPath: cacheURL.path) else { return }
        do {
            let data = try Data(contentsOf: cacheURL)
            let envelope = try WatchSyncSnapshot.makeDecoder().decode(WatchSnapshotCacheEnvelope.self, from: data)
            snapshot = envelope.snapshot
            lastSyncedAt = envelope.receivedAt
        } catch {
            WatchLog.sync.error("Cache do relógio ilegível: \(error.localizedDescription, privacy: .private)")
        }
    }

    private func loadPendingCheckIn() {
        guard let data = try? Data(contentsOf: pendingCheckInURL),
              let payload = try? WatchCheckInPayload.decode(from: data),
              payload.isValid else {
            return
        }
        pendingCheckIn = payload
        // O `transferUserInfo` já está na fila do sistema (sobrevive ao encerramento do app).
        checkInDelivery = .queued
        if let current = snapshot {
            snapshot = current.applyingCheckIn(payload)
        }
    }

    private func persist(_ envelope: WatchSnapshotCacheEnvelope) {
        guard let data = try? WatchSyncSnapshot.makeEncoder().encode(envelope) else { return }
        write(data, to: cacheURL)
    }

    private func persistPendingCheckIn(_ payload: WatchCheckInPayload?) {
        let url = pendingCheckInURL
        guard let payload else {
            Task.detached(priority: .utility) { try? FileManager.default.removeItem(at: url) }
            return
        }
        guard let data = try? payload.encodedJSON() else { return }
        write(data, to: url)
    }

    private func write(_ data: Data, to url: URL) {
        Task.detached(priority: .utility) {
            do {
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try data.write(to: url, options: .atomic)
            } catch {
                WatchLog.sync.error("Falha ao gravar o cache do relógio: \(error.localizedDescription, privacy: .private)")
            }
        }
    }

    /// Aplica um snapshot vindo do iPhone (ignorado em `-useMockData`).
    func apply(_ incoming: WatchSyncSnapshot, receivedAt: Date = Date()) {
        guard !isMockMode else { return }
        if let current = snapshot, incoming.isOlder(than: current) {
            // Fora de ordem (contexto antigo, resposta atrasada, inclusive de ontem): mantém o atual e
            // não mexe no "Atualizado há…", que continua contando a idade do dado que está na tela.
            return
        }

        var resolved = incoming
        if let pending = pendingCheckIn {
            if let phoneUpdatedAt = incoming.journalUpdatedAt,
               incoming.dayKey == pending.dayKey,
               phoneUpdatedAt >= pending.clientTimestamp {
                // O iPhone já gravou este check-in (ou um mais novo): confirmação implícita.
                markCheckInDelivered(pending)
            } else {
                // Ainda na fila: mantém a atualização otimista sobre os dados do iPhone.
                resolved = incoming.applyingCheckIn(pending)
            }
        }

        snapshot = resolved
        // "Atualizado há…" conta desde que o iPhone CALCULOU os números, não desde que chegaram ao pulso:
        // um contexto antigo reenviado (ou entregue com atraso) não pode aparecer como "Atualizado agora".
        let dataTime = Self.dataTimestamp(generatedAt: incoming.generatedAt, receivedAt: receivedAt)
        lastSyncedAt = dataTime
        persist(WatchSnapshotCacheEnvelope(snapshot: resolved, receivedAt: dataTime))
    }

    /// Hora do cálculo no iPhone, limitada à hora de chegada (relógios do iPhone e do Watch podem divergir).
    static func dataTimestamp(generatedAt: Date, receivedAt: Date) -> Date {
        min(generatedAt, receivedAt)
    }

    private func applyIncoming(_ data: Data?) {
        guard let data, let decoded = decodeSnapshot(data) else { return }
        apply(decoded)
    }

    /// Payload ilegível (ex.: versões diferentes no iPhone e no relógio) vai para o log em vez de sumir.
    private func decodeSnapshot(_ data: Data) -> WatchSyncSnapshot? {
        do {
            return try WatchSyncSnapshot.decode(from: data)
        } catch {
            WatchLog.sync.error("Snapshot do iPhone ilegível (\(data.count) bytes): \(error.localizedDescription, privacy: .private)")
            return nil
        }
    }

    // MARK: - WCSession

    private func activateSessionIfPossible() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState != .activated {
            session.activate()
        } else {
            isReachable = session.isReachable
        }
    }

    /// Abertura/reconexão: snapshot de outro dia ou antigo pede atualização ao iPhone, sem háptico nem
    /// aviso de erro (o selo "Offline" e o rodapé já mostram a idade do dado).
    func refreshIfStale(now: Date = Date()) {
        guard !isMockMode, syncState != .syncing else { return }
        // Idade pelo `generatedAt` do iPhone: reaplicar o mesmo contexto na ativação não o torna "novo".
        let isStale = snapshot.map {
            $0.dayKey != DayKey.string(for: now) || now.timeIntervalSince($0.generatedAt) > Self.staleSnapshotAge
        } ?? true
        guard isStale, WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }
        requestSyncFromPhone(silent: true)
    }

    /// "Sincronizar Agora": pede ao iPhone o snapshot mais recente (com háptico de clique e de sucesso).
    func requestSyncFromPhone(silent: Bool = false) {
        guard syncState != .syncing else { return }
        if !silent {
            WKInterfaceDevice.current().play(.click)
        }

        if isMockMode {
            syncState = .syncing
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 600_000_000)
                self?.finishMockSync()
            }
            return
        }

        guard WCSession.isSupported() else {
            finish(with: .unreachable, haptic: .failure)
            return
        }
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else {
            isReachable = false
            if session.activationState != .activated {
                activateSessionIfPossible()
            }
            finish(with: .unreachable, haptic: .failure)
            return
        }

        syncState = .syncing
        refreshTimeoutTask?.cancel()
        refreshTimeoutTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: Self.refreshTimeoutSeconds * 1_000_000_000)
            } catch {
                return // resposta chegou antes: `finish` cancelou o prazo
            }
            guard let self, self.syncState == .syncing else { return }
            self.finish(
                with: silent ? .idle : .failed("O iPhone não respondeu. Mostrando o último dado salvo."),
                haptic: silent ? nil : .failure
            )
        }
        session.sendMessage(
            WatchSyncTransport.refreshRequestMessage,
            replyHandler: { reply in
                let data = reply[WatchSyncTransport.snapshotKey] as? Data
                Task { @MainActor in
                    WatchSyncManager.shared.handleRefreshReply(data, silent: silent)
                }
            },
            errorHandler: { error in
                let message = error.localizedDescription
                Task { @MainActor in
                    WatchSyncManager.shared.finish(
                        with: silent ? .idle : .failed("Falha ao sincronizar: \(message)"),
                        haptic: silent ? nil : .failure
                    )
                }
            }
        )
    }

    private func finishMockSync() {
        if mockEdgeState == .disconnected {
            finish(with: .unreachable, haptic: .failure)
            return
        }
        if snapshot == nil {
            snapshot = WatchSyncSnapshot.mockSample(for: Date())
        }
        lastSyncedAt = Date()
        finish(with: .success, haptic: .success)
    }

    private func handleRefreshReply(_ data: Data?, silent: Bool) {
        guard let data, let decoded = decodeSnapshot(data) else {
            finish(
                with: silent ? .idle : .failed("O iPhone ainda está calculando o dia. Tente em instantes."),
                haptic: silent ? nil : .retry
            )
            return
        }
        apply(decoded)
        finish(with: .success, haptic: silent ? nil : .success)
    }

    private func finish(with state: WatchSyncState, haptic: WKHapticType?) {
        refreshTimeoutTask?.cancel()
        syncState = state
        if let haptic {
            WKInterfaceDevice.current().play(haptic)
        }
        resetStateTask?.cancel()
        resetStateTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled, let self else { return }
            if self.syncState == state {
                self.syncState = .idle
            }
        }
    }

    private func updateReachability(_ reachable: Bool) {
        isReachable = reachable
    }

    // MARK: - Check-in rápido (Fase B2)

    /// Dia do check-in: sempre o dia local de hoje no relógio.
    func checkInDayKey(now: Date = Date()) -> String {
        if isMockMode, let snapshot { return snapshot.dayKey }
        return DayKey.string(for: now)
    }

    /// "Salvar no Diário": grava otimista no cache local, toca `.success` e envia ao iPhone.
    func saveCheckIn(selectedTagIDs: [String], hooper: HooperCheckIn?, now: Date = Date()) {
        let payload = WatchCheckInPayload(
            dayKey: checkInDayKey(now: now),
            selectedTagIDs: selectedTagIDs,
            hooperCheckIn: hooper,
            clientTimestamp: now
        )

        // 1. Atualização otimista imediata (cache local do Watch).
        if let current = snapshot, current.dayKey == payload.dayKey {
            let updated = current.applyingCheckIn(payload)
            snapshot = updated
            if !isMockMode {
                persist(WatchSnapshotCacheEnvelope(snapshot: updated, receivedAt: lastSyncedAt ?? now))
            }
        }
        WKInterfaceDevice.current().play(.success)

        // 2. Entrega ao iPhone.
        if isMockMode {
            deliverMock()
            return
        }
        pendingCheckIn = payload
        persistPendingCheckIn(payload)
        deliver(payload)
    }

    private func deliverMock() {
        guard mockEdgeState != .disconnected else {
            setDelivery(.queued)
            return
        }
        setDelivery(.sending)
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            self?.setDelivery(.delivered)
        }
    }

    private func deliver(_ payload: WatchCheckInPayload) {
        guard WCSession.isSupported(),
              let message = WatchSyncTransport.checkInMessage(payload) else {
            setDelivery(.failed("Falha ao preparar o check-in."))
            return
        }
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else {
            enqueue(payload)
            return
        }

        setDelivery(.sending)
        session.sendMessage(
            message,
            replyHandler: { reply in
                let status = reply[WatchSyncTransport.statusKey] as? String
                let data = reply[WatchSyncTransport.snapshotKey] as? Data
                Task { @MainActor in
                    WatchSyncManager.shared.handleCheckInReply(status: status, snapshotData: data, for: payload)
                }
            },
            errorHandler: { _ in
                Task { @MainActor in
                    WatchSyncManager.shared.fallbackToQueue(payload)
                }
            }
        )

        // Timeout próprio: se o iPhone não responder, cai na fila FIFO do sistema.
        sendTimeoutTask?.cancel()
        sendTimeoutTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: Self.sendMessageTimeoutSeconds * 1_000_000_000)
            guard !Task.isCancelled else { return }
            self?.fallbackToQueue(payload)
        }
    }

    private func fallbackToQueue(_ payload: WatchCheckInPayload) {
        guard pendingCheckIn == payload, checkInDelivery == .sending else { return }
        enqueue(payload)
    }

    /// Enfileira no `transferUserInfo` (FIFO garantido pelo sistema, sem App Groups),
    /// cancelando check-ins antigos ainda na fila: só o mais recente importa.
    private func enqueue(_ payload: WatchCheckInPayload) {
        sendTimeoutTask?.cancel()
        guard WCSession.isSupported(),
              let message = WatchSyncTransport.checkInMessage(payload) else {
            setDelivery(.failed("Falha ao preparar o check-in."))
            return
        }
        let session = WCSession.default
        guard session.activationState == .activated else {
            transferOnActivation = true
            activateSessionIfPossible()
            setDelivery(.queued)
            return
        }
        for transfer in session.outstandingUserInfoTransfers
        where (transfer.userInfo[WatchSyncTransport.actionKey] as? String) == WatchSyncTransport.checkInAction {
            transfer.cancel()
        }
        session.transferUserInfo(message)
        setDelivery(.queued)
    }

    private func handleCheckInReply(status: String?, snapshotData: Data?, for payload: WatchCheckInPayload) {
        sendTimeoutTask?.cancel()
        switch status {
        case WatchSyncTransport.statusApplied, WatchSyncTransport.statusIgnoredOlder:
            markCheckInDelivered(payload)
            applyIncoming(snapshotData)
        default:
            fallbackToQueue(payload)
        }
    }

    private func markCheckInDelivered(_ payload: WatchCheckInPayload) {
        guard pendingCheckIn == payload else { return }
        pendingCheckIn = nil
        persistPendingCheckIn(nil)
        setDelivery(.delivered)
    }

    private func handleUserInfoTransferFinished(_ payload: WatchCheckInPayload?, errorMessage: String?) {
        guard let payload, pendingCheckIn == payload else { return }
        if let errorMessage {
            setDelivery(.failed("Falha ao enviar: \(errorMessage)"))
        } else {
            markCheckInDelivered(payload)
        }
    }

    private func flushTransferOnActivation() {
        guard transferOnActivation, let pending = pendingCheckIn else { return }
        transferOnActivation = false
        enqueue(pending)
    }

    private func setDelivery(_ state: WatchCheckInDelivery) {
        checkInDelivery = state
        resetDeliveryTask?.cancel()
        guard state == .delivered else { return }
        resetDeliveryTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled, let self else { return }
            if self.checkInDelivery == .delivered {
                self.checkInDelivery = .idle
            }
        }
    }

    // MARK: - WCSessionDelegate

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        let data = session.receivedApplicationContext[WatchSyncTransport.snapshotKey] as? Data
        let reachable = session.isReachable
        Task { @MainActor in
            let manager = WatchSyncManager.shared
            manager.updateReachability(reachable)
            manager.applyIncoming(data)
            manager.flushTransferOnActivation()
            manager.refreshIfStale()
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in
            let manager = WatchSyncManager.shared
            manager.updateReachability(reachable)
            if reachable {
                manager.refreshIfStale()
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let data = applicationContext[WatchSyncTransport.snapshotKey] as? Data
        Task { @MainActor in
            WatchSyncManager.shared.applyIncoming(data)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didFinish userInfoTransfer: WCSessionUserInfoTransfer,
        error: Error?
    ) {
        let payload = WatchSyncTransport.checkIn(from: userInfoTransfer.userInfo)
        let message = error?.localizedDescription
        Task { @MainActor in
            WatchSyncManager.shared.handleUserInfoTransferFinished(payload, errorMessage: message)
        }
    }
}
