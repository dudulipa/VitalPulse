import Foundation
import os
import UIKit
import WatchConnectivity

/// O que aconteceu com um check-in vindo do Watch.
enum WatchCheckInOutcome {
    case applied
    case ignoredOlder
    /// O diário não abre agora (ex.: iPhone reiniciado e ainda bloqueado): nada foi gravado.
    case journalUnavailable
}

/// Ponte iPhone ↔ Apple Watch (Fases B1/B2).
///
/// O iPhone é a fonte autoritativa: lê o Apple Saúde, roda os motores v3 e publica um
/// `WatchSyncSnapshot` (< 32 KB) via `updateApplicationContext`. Na Fase B2 recebe de volta o
/// `WatchCheckInPayload` (Tags + Hooper) por `sendMessage` ou `transferUserInfo`, aplica no
/// `JournalStore` (merge não destrutivo) e republica o snapshot. Singleton retido
/// permanentemente desde o `init()` do `VitalPulseApp` (o delegate nunca é desalocado).
@MainActor
final class PhoneWatchSyncManager: NSObject, WCSessionDelegate {
    static let shared = PhoneWatchSyncManager()
    /// Snapshot idêntico ao anterior só é reenviado após este intervalo (menor que o "dado antigo" do Watch).
    static let republishInterval: TimeInterval = 10 * 60
    /// Bateria, diário e tema mudando em sequência viram um envio só.
    static let pushDebounce: Duration = .milliseconds(1500)

    private var lastSnapshot: WatchSyncSnapshot?

    /// Acionado quando o Watch pede `requestRefresh` (o `AppState` recalcula e republica).
    var onRefreshRequested: (() -> Void)?

    /// Aplica o check-in no `JournalStore` (o `AppState` faz o merge e republica).
    /// Check-ins que chegam antes da conexão (lançamento em background) ou com o diário fechado ficam em buffer.
    var onCheckInReceived: ((WatchCheckInPayload) -> WatchCheckInOutcome)? {
        didSet { retryBufferedCheckIns() }
    }

    /// Último JSON publicado: responde ao Watch sem saltar de thread, inclusive logo após abrir em segundo plano.
    nonisolated private let replyStore: SnapshotReplyStore
    private var pendingContextData: Data?
    private var pushTask: Task<Void, Never>?
    private var bufferedCheckIns: [WatchCheckInPayload] = []

    private override init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        replyStore = SnapshotReplyStore(
            url: caches
                .appendingPathComponent("VitalPulseWatchSync", isDirectory: true)
                .appendingPathComponent("phone-last-snapshot.json")
        )
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState != .activated {
            session.activate()
        }
    }

    /// Constrói e publica o `WatchSyncSnapshot` (incluindo resumos históricos compactos de 14 dias e tendências)
    /// a partir dos motores v3 e do cache de histórico do iPhone.
    func publishSnapshot(
        summary: ComputedDaySummary,
        rawMetrics: RawDayMetrics?,
        journalEntry: DailyJournalEntry?,
        hasBiometricData: Bool,
        themeAccentModeRaw: String?,
        historySamples: [DailyBaselineSample],
        generatedAt: Date = Date(),
        calendar: Calendar = .current
    ) {
        let snapshot = WatchSyncSnapshot.make(
            summary: summary,
            rawMetrics: rawMetrics,
            journalEntry: journalEntry,
            hasBiometricData: hasBiometricData,
            themeAccentModeRaw: themeAccentModeRaw,
            historySamples: historySamples,
            generatedAt: generatedAt,
            calendar: calendar
        )
        publish(snapshot)
    }

    /// Publica o snapshot do dia atual.
    func publish(_ snapshot: WatchSyncSnapshot) {
        // Recálculo sem mudança real (TTL / observers do Saúde): não gasta rádio nem bateria do Watch.
        // Reenvia mesmo sem mudança a cada `republishInterval` para o Watch saber que o dado segue atual.
        if let last = lastSnapshot,
           snapshot.generatedAt.timeIntervalSince(last.generatedAt) < Self.republishInterval {
            var candidate = snapshot
            candidate.generatedAt = last.generatedAt
            if candidate == last { return }
        }
        let data: Data
        do {
            data = try snapshot.encodedJSON()
        } catch {
            AppLog.watchSync.error("Falha ao codificar WatchSyncSnapshot: \(error.localizedDescription, privacy: .private)")
            return
        }
        guard data.count < WatchSyncSnapshot.maxPayloadBytes else {
            AppLog.watchSync.fault("WatchSyncSnapshot excedeu 32 KB: \(data.count) bytes")
            return
        }

        lastSnapshot = snapshot
        replyStore.set(data)
        pendingContextData = data
        schedulePush()
    }

    /// Logo após abrir o app ainda não houve cálculo: vale o último snapshot salvo.
    var currentSnapshot: WatchSyncSnapshot? {
        lastSnapshot ?? replyStore.get().flatMap { try? WatchSyncSnapshot.decode(from: $0) }
    }

    /// Atualiza só o check-in (Tags + Hooper) no último snapshot do mesmo dia.
    func publishJournalUpdate(dayKey: String, entry: DailyJournalEntry?) {
        guard let current = currentSnapshot, current.dayKey == dayKey else { return }
        let updated = current.applyingJournal(entry)
        guard updated != current else { return }
        publish(updated)
    }

    /// Atualiza imediatamente o tema selecionado (`themeAccentModeRaw`) no último snapshot do Watch.
    func publishThemeUpdate(themeAccentModeRaw: String) {
        guard let current = currentSnapshot else { return }
        let updated = current.applyingTheme(themeAccentModeRaw)
        guard updated != current else { return }
        publish(updated)
    }

    // MARK: - Check-in vindo do Watch (Fase B2)

    /// Aplica o check-in e devolve o status para o `replyHandler`.
    private func handleCheckIn(_ payload: WatchCheckInPayload) -> String {
        switch onCheckInReceived?(payload) ?? .journalUnavailable {
        case .applied:
            return WatchSyncTransport.statusApplied
        case .ignoredOlder:
            return WatchSyncTransport.statusIgnoredOlder
        case .journalUnavailable:
            // O Watch reenvia o mesmo check-in pela fila do sistema.
            if !bufferedCheckIns.contains(where: { $0.id == payload.id }) {
                bufferedCheckIns.append(payload)
            }
            return WatchSyncTransport.statusUnavailable
        }
    }

    /// Chamado quando o diário passa a abrir.
    func retryBufferedCheckIns() {
        guard onCheckInReceived != nil, !bufferedCheckIns.isEmpty else { return }
        let pending = bufferedCheckIns.sorted { $0.clientTimestamp < $1.clientTimestamp }
        bufferedCheckIns.removeAll()
        for payload in pending {
            _ = handleCheckIn(payload)
        }
    }

    // MARK: - Envio

    private func schedulePush() {
        pushTask?.cancel()
        // Em segundo plano o iOS pode suspender o app antes do fim da espera.
        guard UIApplication.shared.applicationState == .active else {
            pushPendingContext()
            return
        }
        pushTask = Task { [weak self] in
            try? await Task.sleep(for: Self.pushDebounce)
            guard !Task.isCancelled else { return }
            self?.pushPendingContext()
        }
    }

    /// Envia o snapshot pendente. Se não der (sessão inativa, app do Watch ausente), ele continua pendente.
    func pushPendingContext() {
        pushTask?.cancel()
        guard let data = pendingContextData, WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else {
            activate()
            return
        }
        guard session.isPaired, session.isWatchAppInstalled else { return }
        do {
            try session.updateApplicationContext(WatchSyncTransport.payload(snapshotData: data))
            pendingContextData = nil
        } catch {
            AppLog.watchSync.error("Falha ao enviar o snapshot ao Watch: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Só recalcula com o Apple Saúde acessível: com o iPhone bloqueado o HealthKit devolve vazio
    /// e o recálculo apagaria o dia em cache. Nesse caso o Watch fica com o snapshot já respondido.
    private func handleRefreshRequest() {
        guard UIApplication.shared.isProtectedDataAvailable else { return }
        onRefreshRequested?()
    }

    /// Sessão ativada ou relógio trocado: o app do Watch pode ainda não ter recebido nada.
    private func pushAfterSessionChange() {
        if pendingContextData == nil { pendingContextData = replyStore.get() }
        pushPendingContext()
    }

    // MARK: - WCSessionDelegate

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        if let error {
            AppLog.watchSync.error("Falha ao ativar a sessão com o Watch: \(error.localizedDescription, privacy: .public)")
        }
        Task { @MainActor in PhoneWatchSyncManager.shared.pushAfterSessionChange() }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        // Troca de relógio pareado: reativa a sessão para o novo Watch.
        WCSession.default.activate()
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in PhoneWatchSyncManager.shared.pushAfterSessionChange() }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        if let payload = WatchSyncTransport.checkIn(from: message) {
            Task { @MainActor in _ = PhoneWatchSyncManager.shared.handleCheckIn(payload) }
            return
        }
        guard (message[WatchSyncTransport.actionKey] as? String) == WatchSyncTransport.requestRefreshAction else {
            return
        }
        Task { @MainActor in PhoneWatchSyncManager.shared.handleRefreshRequest() }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        let action = message[WatchSyncTransport.actionKey] as? String

        if action == WatchSyncTransport.checkInAction {
            guard let payload = WatchSyncTransport.checkIn(from: message) else {
                replyHandler([WatchSyncTransport.statusKey: WatchSyncTransport.statusInvalid])
                return
            }
            // Responde depois do merge para o Watch confirmar o selo "Salvo no Diário".
            let reply = ReplyHandlerBox(replyHandler)
            Task { @MainActor in
                let manager = PhoneWatchSyncManager.shared
                let status = manager.handleCheckIn(payload)
                var response = WatchSyncTransport.payload(snapshotData: manager.replyStore.get())
                response[WatchSyncTransport.statusKey] = status
                reply.handler(response)
            }
            return
        }

        guard action == WatchSyncTransport.requestRefreshAction else {
            replyHandler([WatchSyncTransport.statusKey: WatchSyncTransport.statusUnknownAction])
            return
        }
        // Responde imediatamente com o snapshot mais recente e dispara o recálculo;
        // o resultado novo chega ao Watch pelo `updateApplicationContext`.
        replyHandler(WatchSyncTransport.payload(snapshotData: replyStore.getAfterLoading()))
        Task { @MainActor in PhoneWatchSyncManager.shared.handleRefreshRequest() }
    }

    /// Fila FIFO do sistema: check-ins feitos com o iPhone fora de alcance.
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        guard let payload = WatchSyncTransport.checkIn(from: userInfo) else { return }
        Task { @MainActor in _ = PhoneWatchSyncManager.shared.handleCheckIn(payload) }
    }
}

/// Último JSON publicado, em memória (acesso seguro entre threads) e em disco (fila serial, fora da main).
final class SnapshotReplyStore: @unchecked Sendable {
    private let ioQueue = DispatchQueue(label: "vitalpulse.watch-snapshot-io", qos: .userInitiated)
    private let lock = NSLock()
    private let url: URL
    private var data: Data?

    init(url: URL) {
        self.url = url
        ioQueue.async { [self] in
            guard let saved = try? Data(contentsOf: url) else { return } // primeira execução
            lock.withLock { if data == nil { data = saved } }
        }
    }

    func get() -> Data? {
        lock.withLock { data }
    }

    /// Nunca na main. Espera a leitura do disco: o pedido do Watch pode ter acabado de abrir o app.
    func getAfterLoading() -> Data? {
        ioQueue.sync {}
        return get()
    }

    func set(_ newValue: Data) {
        lock.withLock { data = newValue }
        ioQueue.async { [url] in
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try newValue.write(to: url, options: .atomic)
            } catch {
                AppLog.watchSync.error("Falha ao salvar o último snapshot do Watch: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}

/// Transporta o `replyHandler` do WCSession até o MainActor (chamado uma única vez).
private struct ReplyHandlerBox: @unchecked Sendable {
    let handler: ([String: Any]) -> Void

    init(_ handler: @escaping ([String: Any]) -> Void) {
        self.handler = handler
    }
}
