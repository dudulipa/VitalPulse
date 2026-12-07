import Foundation
import UIKit
import WatchConnectivity

/// Ponte iPhone â†’ Apple Watch (Fase B1).
///
/// O iPhone Ã© a fonte autoritativa: lÃª o Apple SaÃºde, roda os motores v3 e publica um
/// `WatchSyncSnapshot` (< 32 KB) via `updateApplicationContext`. Singleton retido
/// permanentemente desde o `init()` do `VitalPulseApp` (o delegate nunca Ã© desalocado).
@MainActor
final class PhoneWatchSyncManager: NSObject, WCSessionDelegate {
    static let shared = PhoneWatchSyncManager()

    private(set) var lastSnapshot: WatchSyncSnapshot?
    private(set) var lastPublishedAt: Date?
    private(set) var lastErrorDescription: String?

    /// Acionado quando o Watch pede `requestRefresh` (o `AppState` recalcula e republica).
    var onRefreshRequested: (() -> Void)?

    /// CÃ³pia thread-safe do Ãºltimo JSON para responder no `replyHandler` sem saltar de thread.
    nonisolated private let replyStore = SnapshotReplyStore()
    private var pendingContextData: Data?
    private let cacheURL: URL

    private override init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.cacheURL = caches
            .appendingPathComponent("VitalPulseWatchSync", isDirectory: true)
            .appendingPathComponent("phone-last-snapshot.json")
        super.init()

        // Cold start (inclusive lanÃ§amento em background pelo Watch): responde com o Ãºltimo snapshot salvo.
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

    /// Publica o snapshot do dia atual. Coalescido pelo prÃ³prio `updateApplicationContext`.
    func publish(_ snapshot: WatchSyncSnapshot) {
        guard let data = try? snapshot.encodedJSON() else {
            lastErrorDescription = "Falha ao codificar WatchSyncSnapshot"
            return
        }
        guard data.count < WatchSyncSnapshot.maxPayloadBytes else {
            lastErrorDescription = "WatchSyncSnapshot excedeu 32 KB (\(data.count) bytes)"
            return
        }

        lastSnapshot = snapshot
        replyStore.set(data)
        persist(data)
        pushApplicationContext(data)
    }

    /// Atualiza sÃ³ o check-in (Tags + Hooper) no Ãºltimo snapshot do mesmo dia.
    func publishJournalUpdate(dayKey: String, entry: DailyJournalEntry?) {
        guard let current = lastSnapshot, current.dayKey == dayKey else { return }
        let updated = current.applyingJournal(entry)
        guard updated != current else { return }
        publish(updated)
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
            // MantÃ©m pendente: serÃ¡ enviado quando o app do Watch for instalado.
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

    /// SÃ³ recalcula com o Apple SaÃºde acessÃ­vel: com o iPhone bloqueado o HealthKit devolve vazio
    /// e o recÃ¡lculo apagaria o dia em cache. Nesse caso o Watch fica com o snapshot jÃ¡ respondido.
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
            let fm = FileManager.default
            try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: url, options: .atomic)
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
        // Troca de relÃ³gio pareado: reativa a sessÃ£o para o novo Watch.
        WCSession.default.activate()
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in PhoneWatchSyncManager.shared.flushPendingContext() }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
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
        guard (message[WatchSyncTransport.actionKey] as? String) == WatchSyncTransport.requestRefreshAction else {
            replyHandler([WatchSyncTransport.statusKey: WatchSyncTransport.statusUnknownAction])
            return
        }
        // Responde imediatamente com o snapshot mais recente e dispara o recÃ¡lculo;
        // o resultado novo chega ao Watch pelo `updateApplicationContext`.
        replyHandler(WatchSyncTransport.payload(snapshotData: replyStore.get()))
        Task { @MainActor in PhoneWatchSyncManager.shared.handleRefreshRequest() }
    }
}

/// Armazena o Ãºltimo JSON publicado com acesso seguro entre threads.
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
