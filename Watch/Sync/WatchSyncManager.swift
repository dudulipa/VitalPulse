import Foundation
import WatchConnectivity
import WatchKit

/// Páginas verticais do app no pulso (`-watchPage <battery|vitals|stress>`).
enum WatchPage: String, CaseIterable, Hashable, Identifiable, Sendable {
    case battery
    case vitals
    case stress

    var id: String { rawValue }

    static func parse(from arguments: [String]) -> WatchPage? {
        guard let flagIndex = arguments.firstIndex(of: "-watchPage") else { return nil }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else { return nil }
        return WatchPage(rawValue: arguments[valueIndex].trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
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

/// Último snapshot recebido + horário de recebimento, persistido para abertura instantânea.
struct WatchSnapshotCacheEnvelope: Codable, Equatable {
    let snapshot: WatchSyncSnapshot
    let receivedAt: Date
}

/// Lado watchOS da ponte WatchConnectivity (Fase B1).
///
/// O `WCSession` é a fonte autoritativa de dados no pulso: o iPhone roda os motores v3
/// e envia o `WatchSyncSnapshot`. Singleton retido na raiz do `VitalPulseWatchApp`.
@MainActor
final class WatchSyncManager: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchSyncManager()

    @Published private(set) var snapshot: WatchSyncSnapshot?
    @Published private(set) var lastSyncedAt: Date?
    @Published private(set) var isReachable = false
    @Published private(set) var syncState: WatchSyncState = .idle

    let isMockMode: Bool
    let initialPage: WatchPage
    private let cacheURL: URL
    private var resetStateTask: Task<Void, Never>?

    static var defaultCacheURL: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return caches
            .appendingPathComponent("VitalPulseWatchSync", isDirectory: true)
            .appendingPathComponent("watch-last-snapshot.json")
    }

    init(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        cacheURL: URL? = nil,
        activateSession: Bool = true,
        now: Date = Date()
    ) {
        self.isMockMode = arguments.contains("-useMockData")
        self.initialPage = WatchPage.parse(from: arguments) ?? .battery
        self.cacheURL = cacheURL ?? Self.defaultCacheURL
        super.init()

        if isMockMode {
            // Screenshots determinísticos do CI: zero dados reais, zero WCSession.
            snapshot = WatchSyncSnapshot.mockSample(for: now)
            lastSyncedAt = now.addingTimeInterval(-2 * 60)
            return
        }

        // Cold start < 100 ms: JSON pequeno (< 32 KB) lido de forma síncrona do cachesDirectory.
        loadCachedSnapshot()
        if activateSession {
            activateSessionIfPossible()
        }
    }

    // MARK: - Cache local

    private func loadCachedSnapshot() {
        guard let data = try? Data(contentsOf: cacheURL),
              let envelope = try? WatchSyncSnapshot.makeDecoder().decode(WatchSnapshotCacheEnvelope.self, from: data) else {
            return
        }
        snapshot = envelope.snapshot
        lastSyncedAt = envelope.receivedAt
    }

    private func persist(_ envelope: WatchSnapshotCacheEnvelope) {
        guard let data = try? WatchSyncSnapshot.makeEncoder().encode(envelope) else { return }
        let url = cacheURL
        Task.detached(priority: .utility) {
            try? FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try? data.write(to: url, options: .atomic)
        }
    }

    /// Aplica um snapshot vindo do iPhone (ignorado em `-useMockData`).
    func apply(_ incoming: WatchSyncSnapshot, receivedAt: Date = Date()) {
        guard !isMockMode else { return }
        if let current = snapshot,
           current.dayKey == incoming.dayKey,
           current.generatedAt > incoming.generatedAt {
            // Snapshot mais antigo do mesmo dia chegando fora de ordem: mantém o atual.
            lastSyncedAt = receivedAt
            return
        }
        snapshot = incoming
        lastSyncedAt = receivedAt
        persist(WatchSnapshotCacheEnvelope(snapshot: incoming, receivedAt: receivedAt))
    }

    private func applyIncoming(_ data: Data?) {
        guard let data, let decoded = try? WatchSyncSnapshot.decode(from: data) else { return }
        apply(decoded)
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

    /// "Sincronizar Agora": pede ao iPhone o snapshot mais recente (com háptico de clique e de sucesso).
    func requestSyncFromPhone() {
        guard syncState != .syncing else { return }
        WKInterfaceDevice.current().play(.click)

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
        session.sendMessage(
            WatchSyncTransport.refreshRequestMessage,
            replyHandler: { reply in
                let data = reply[WatchSyncTransport.snapshotKey] as? Data
                Task { @MainActor in
                    WatchSyncManager.shared.handleRefreshReply(data)
                }
            },
            errorHandler: { error in
                let message = error.localizedDescription
                Task { @MainActor in
                    WatchSyncManager.shared.finish(with: .failed("Falha ao sincronizar: \(message)"), haptic: .failure)
                }
            }
        )
    }

    private func finishMockSync() {
        lastSyncedAt = Date()
        finish(with: .success, haptic: .success)
    }

    private func handleRefreshReply(_ data: Data?) {
        guard let data, let decoded = try? WatchSyncSnapshot.decode(from: data) else {
            finish(with: .failed("O iPhone ainda está calculando o dia. Tente em instantes."), haptic: .retry)
            return
        }
        apply(decoded)
        finish(with: .success, haptic: .success)
    }

    private func finish(with state: WatchSyncState, haptic: WKHapticType) {
        syncState = state
        WKInterfaceDevice.current().play(haptic)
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
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in
            WatchSyncManager.shared.updateReachability(reachable)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let data = applicationContext[WatchSyncTransport.snapshotKey] as? Data
        Task { @MainActor in
            WatchSyncManager.shared.applyIncoming(data)
        }
    }
}
