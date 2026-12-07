// Fase B0 — Rodada 1: tela diagnóstica no Apple Watch (sem entitlements especiais).
import SwiftUI
import WatchConnectivity

@main
struct WatchProbeWatchApp: App {
    // Referência forte permanente ao delegate do WCSession.
    @StateObject private var session = WatchProbeSession.shared

    var body: some Scene {
        WindowGroup {
            WatchProbeView()
                .environmentObject(session)
        }
    }
}

// MARK: - WCSession (singleton retido)

@MainActor
final class WatchProbeSession: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchProbeSession()

    @Published var activationState: WCSessionActivationState = .notActivated
    @Published var isReachable = false
    @Published var lastContext = "—"
    @Published var lastMessage = "—"
    @Published var lastStatus = "—"

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func refresh() {
        guard WCSession.isSupported() else { return }
        activationState = WCSession.default.activationState
        isReachable = WCSession.default.isReachable
    }

    func sendPong() {
        let s = WCSession.default
        let ts = WatchClock.now()
        let payload: [String: Any] = ["pong": ts]
        if s.isReachable {
            s.sendMessage(payload, replyHandler: { reply in
                let ack = reply["ack"] as? String ?? "?"
                Task { @MainActor in
                    WatchProbeSession.shared.lastStatus = "Pong \(ts) ack \(ack)"
                }
            }, errorHandler: { error in
                let msg = error.localizedDescription
                // Fallback em fila do próprio WCSession.
                WCSession.default.transferUserInfo(payload)
                Task { @MainActor in
                    WatchProbeSession.shared.lastStatus = "erro msg (\(msg)); userInfo enfileirado"
                }
            })
            lastStatus = "Pong \(ts) enviado (message)"
        } else {
            s.transferUserInfo(payload)
            lastStatus = "Pong \(ts) enfileirado (userInfo)"
        }
    }

    // MARK: WCSessionDelegate

    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        let msg = error?.localizedDescription
        let ctx = session.receivedApplicationContext["ping"] as? String
        Task { @MainActor in
            let me = WatchProbeSession.shared
            me.refresh()
            if let ctx { me.lastContext = "ping \(ctx)" }
            if let msg { me.lastStatus = "activation: \(msg)" }
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in WatchProbeSession.shared.refresh() }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let ping = applicationContext["ping"] as? String ?? "?"
        Task { @MainActor in
            WatchProbeSession.shared.lastContext = "ping \(ping) @ \(WatchClock.now())"
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let ping = message["ping"] as? String ?? "?"
        Task { @MainActor in
            WatchProbeSession.shared.lastMessage = "ping \(ping) @ \(WatchClock.now())"
        }
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        let ping = message["ping"] as? String ?? "?"
        replyHandler(["ack": WatchClock.now()])
        Task { @MainActor in
            WatchProbeSession.shared.lastMessage = "ping \(ping) @ \(WatchClock.now())"
        }
    }
}

enum WatchClock {
    static func now() -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f.string(from: Date())
    }
}

extension WCSessionActivationState {
    var probeLabel: String {
        switch self {
        case .notActivated: return "notActivated(0)"
        case .inactive: return "inactive(1)"
        case .activated: return "activated(2)"
        @unknown default: return "unknown(\(rawValue))"
        }
    }
}

// MARK: - Coerência Bundle ID x Companion ID

struct IdentityCheck {
    let bundleID: String
    let companionID: String

    static func current() -> IdentityCheck {
        IdentityCheck(
            bundleID: Bundle.main.bundleIdentifier ?? "nil",
            companionID: Bundle.main.object(forInfoDictionaryKey: "WKCompanionAppBundleIdentifier") as? String ?? "nil"
        )
    }

    /// Coerente quando o Bundle ID do Watch começa com "<Companion ID>." (ex.: <companion>.watchkitapp[.SUFIXO]).
    var isCoherent: Bool {
        companionID != "nil" && bundleID.hasPrefix(companionID + ".")
    }
}

// MARK: - UI

struct WatchProbeView: View {
    @EnvironmentObject private var session: WatchProbeSession
    private let identity = IdentityCheck.current()
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(identity.isCoherent ? Color.green : Color.red)
                        .frame(width: 12, height: 12)
                    Text(identity.isCoherent ? "IDs coerentes" : "IDs divergentes")
                        .font(.system(.footnote, design: .monospaced).bold())
                        .foregroundStyle(identity.isCoherent ? Color.green : Color.red)
                }

                row("Bundle ID:", identity.bundleID)
                row("Companion ID:", identity.companionID)
                row("WCSession:", session.activationState.probeLabel)
                row("isReachable:", String(session.isReachable))
                row("Context:", session.lastContext)
                row("Message:", session.lastMessage)

                Button("Responder Pong ao iPhone") {
                    session.sendPong()
                }
                .font(.system(.footnote, design: .monospaced).bold())

                row("Status:", session.lastStatus)
            }
        }
        .onAppear { session.refresh() }
        .onReceive(timer) { _ in session.refresh() }
    }

    private func row(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.caption2, design: .monospaced))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
