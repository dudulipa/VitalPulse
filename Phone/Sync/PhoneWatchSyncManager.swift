import Foundation
import os
import UIKit
import WatchConnectivity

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

    private(set) var lastSnapshot: WatchSyncSnapshot?
    private(set) var lastPublishedAt: Date?
    private(set) var lastErrorDescription: String?

    /// Acionado quando o Watch pede `requestRefresh` (o `AppState` recalcula e republica).
    var onRefreshRequested: (() -> Void)?

    /// Aplica o check-in no `JournalStore` (o `AppState` faz o merge e republica). Retorna se mudou.
    /// Check-ins que chegam antes da conexão (lançamento em background) ficam em buffer.
    var onCheckInReceived: ((WatchCheckInPayload) -> Bool)? {
        didSet { flushBufferedCheckIns() }
    }

    /// Cópia thread-safe do último JSON para responder no `replyHandler` sem saltar de thread.
    nonisolated private let replyStore = SnapshotReplyStore()
    private var pendingContextData: Data?
    private var bufferedCheckIns: [WatchCheckInPayload] = []
    private let cacheURL: URL

    private override init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.cacheURL = caches
            .appendingPathComponent("VitalPulseWatchSync", isDirectory: true)
            .appendingPathComponent("phone-last-snapshot.json")
        super.init()

        // Cold start (inclusive lançamento em background pelo Watch): responde com o último snapshot salvo.
        if let data = try? Data(contentsOf: cacheURL),
           let snapshot = try? WatchSyncSnapshot.decode(from: data) {
            lastSnapshot = snapshot
            replyStore.set(data)
        }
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

    /// Publica o snapshot do dia atual. Coalescido pelo próprio `updateApplicationContext`.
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
            lastErrorDescription = "Falha ao codificar WatchSyncSnapshot"
            AppLog.watchSync.error("Falha ao codificar WatchSyncSnapshot: \(error.localizedDescription, privacy: .private)")
            return
        }
        guard data.count < WatchSyncSnapshot.maxPayloadBytes else {
            lastErrorDescription = "WatchSyncSnapshot excedeu 32 KB (\(data.count) bytes)"
            AppLog.watchSync.fault("WatchSyncSnapshot excedeu 32 KB: \(data.count) bytes")
            return
        }

        lastSnapshot = snapshot
        replyStore.set(data)
        persist(data)
        pushApplicationContext(data)
    }

    /// Atualiza só o check-in (Tags + Hooper) no último snapshot do mesmo dia.
    func publishJournalUpdate(dayKey: String, entry: DailyJournalEntry?) {
        guard let current = lastSnapshot, current.dayKey == dayKey else { return }
        let updated = current.applyingJournal(entry)
        guard updated != current else { return }
        publish(updated)
    }

    /// Atualiza imediatamente o tema selecionado (`themeAccentModeRaw`) no último snapshot do Watch.
    func publishThemeUpdate(themeAccentModeRaw: String) {
        guard let current = lastSnapshot else { return }
        let updated = current.applyingTheme(themeAccentModeRaw)
        guard updated != current else { return }
        publish(updated)
    }

    // MARK: - Check-in vindo do Watch (Fase B2)

    /// Aplica o check-in e devolve o status para o `replyHandler`.
    private func handleCheckIn(_ payload: WatchCheckInPayload) -> String {
        guard let handler = onCheckInReceived else {
            bufferedCheckIns.append(payload)
            return WatchSyncTransport.statusApplied
        }
        return handler(payload) ? WatchSyncTransport.statusApplied : WatchSyncTransport.statusIgnoredOlder
    }

    private func flushBufferedCheckIns() {
        guard let handler = onCheckInReceived, !bufferedCheckIns.isEmpty else { return }
        let pending = bufferedCheckIns.sorted { $0.clientTimestamp < $1.clientTimestamp }
        bufferedCheckIns.removeAll()
        for payload in pending {
            _ = handler(payload)
        }
    }

    // MARK: - Envio

    private func pushApplicationContext(_ data: Data) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else {
            pendingContextData = data
            activate()
            return
        }
        guard session.isPaired, session.isWatchAppInstalled else {
            // Mantém pendente: será enviado quando o app do Watch for instalado.
            pendingContextData = data
            return
        }
        do {
            try session.updateApplicationContext(WatchSyncTransport.payload(snapshotData: data))
            pendingContextData = nil
            lastPublishedAt = Date()
            lastErrorDescription = nil
        } catch {
            pendingContextData = data
            lastErrorDescription = error.localizedDescription
        }
    }

    /// Só recalcula com o Apple Saúde acessível: com o iPhone bloqueado o HealthKit devolve vazio
    /// e o recálculo apagaria o dia em cache. Nesse caso o Watch fica com o snapshot já respondido.
    private func handleRefreshRequest() {
        guard UIApplication.shared.isProtectedDataAvailable else { return }
        onRefreshRequested?()
    }

    private func flushPendingContext() {
        if let pending = pendingContextData ?? replyStore.get() {
            pushApplicationContext(pending)
        }
    }

    private func persist(_ data: Data) {
        let url = cacheURL
        Task.detached(priority: .utility) {
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: url, options: .atomic)
            } catch {
                AppLog.watchSync.error("Falha ao salvar o último snapshot do Watch: \(error.localizedDescription, privacy: .private)")
            }
        }
    }

    // MARK: - WCSessionDelegate

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        let message = error?.localizedDescription
        Task { @MainActor in
            let manager = PhoneWatchSyncManager.shared
            if let message { manager.lastErrorDescription = message }
            manager.flushPendingContext()
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        // Troca de relógio pareado: reativa a sessão para o novo Watch.
        WCSession.default.activate()
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in PhoneWatchSyncManager.shared.flushPendingContext() }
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
        replyHandler(WatchSyncTransport.payload(snapshotData: replyStore.get()))
        Task { @MainActor in PhoneWatchSyncManager.shared.handleRefreshRequest() }
    }

    /// Fila FIFO do sistema: check-ins feitos com o iPhone fora de alcance.
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        guard let payload = WatchSyncTransport.checkIn(from: userInfo) else { return }
        Task { @MainActor in _ = PhoneWatchSyncManager.shared.handleCheckIn(payload) }
    }
}

/// Armazena o último JSON publicado com acesso seguro entre threads.
final class SnapshotReplyStore: @unchecked Sendable {
    private let lock = NSLock()
    private var data: Data?

    func set(_ newValue: Data?) {
        lock.lock()
        data = newValue
        lock.unlock()
    }

    func get() -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return data
    }
}

/// Transporta o `replyHandler` do WCSession até o MainActor (chamado uma única vez).
private struct ReplyHandlerBox: @unchecked Sendable {
    let handler: ([String: Any]) -> Void

    init(_ handler: @escaping ([String: Any]) -> Void) {
        self.handler = handler
    }
}
