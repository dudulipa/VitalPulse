// Fase B0 — Rodada 2: tela diagnóstica do iPhone (entitlement healthkit; leitura HK é feita no Watch).
import SwiftUI
import WatchConnectivity

@main
struct WatchProbeApp: App {
    // Referência forte permanente ao delegate do WCSession.
    @StateObject private var session = PhoneProbeSession.shared

    var body: some Scene {
        WindowGroup {
            PhoneProbeView()
                .environmentObject(session)
        }
    }
}

// MARK: - WCSession (singleton retido)

@MainActor
final class PhoneProbeSession: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = PhoneProbeSession()

    @Published var supported = WCSession.isSupported()
    @Published var activationState: WCSessionActivationState = .notActivated
    @Published var isPaired = false
    @Published var isWatchAppInstalled = false
    @Published var isReachable = false
    @Published var lastPingSent = "—"
    @Published var lastPong = "—"
    @Published var lastError = "—"

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func refresh() {
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        activationState = s.activationState
        isPaired = s.isPaired
        isWatchAppInstalled = s.isWatchAppInstalled
        isReachable = s.isReachable
    }

    func sendPing() {
        guard WCSession.isSupported() else { lastError = "WCSession não suportado"; return }
        let s = WCSession.default
        let ts = ProbeClock.now()
        lastPingSent = ts
        do {
            try s.updateApplicationContext(["ping": ts])
        } catch {
            lastError = "context: \(error.localizedDescription)"
        }
        guard s.isReachable else {
            lastError = "sendMessage: Watch não alcançável (context enviado)"
            return
        }
        s.sendMessage(["ping": ts], replyHandler: { reply in
            let ack = reply["ack"] as? String ?? "?"
            Task { @MainActor in
                PhoneProbeSession.shared.lastPong = "ack \(ack) @ \(ProbeClock.now())"
            }
        }, errorHandler: { error in
            let msg = error.localizedDescription
            Task { @MainActor in
                PhoneProbeSession.shared.lastError = "sendMessage: \(msg)"
            }
        })
    }

    // MARK: WCSessionDelegate

    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        let msg = error?.localizedDescription
        Task { @MainActor in
            let me = PhoneProbeSession.shared
            me.refresh()
            if let msg { me.lastError = "activation: \(msg)" }
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {
        Task { @MainActor in PhoneProbeSession.shared.refresh() }
    }

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        // Reativa após troca de relógio pareado.
        WCSession.default.activate()
        Task { @MainActor in PhoneProbeSession.shared.refresh() }
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in PhoneProbeSession.shared.refresh() }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in PhoneProbeSession.shared.refresh() }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let pong = message["pong"] as? String ?? "?"
        Task { @MainActor in
            PhoneProbeSession.shared.lastPong = "Pong \(pong) via message @ \(ProbeClock.now())"
        }
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        let pong = message["pong"] as? String ?? "?"
        replyHandler(["ack": ProbeClock.now()])
        Task { @MainActor in
            PhoneProbeSession.shared.lastPong = "Pong \(pong) via message @ \(ProbeClock.now())"
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        let pong = userInfo["pong"] as? String ?? "?"
        Task { @MainActor in
            PhoneProbeSession.shared.lastPong = "Pong \(pong) via userInfo @ \(ProbeClock.now())"
        }
    }
}

enum ProbeClock {
    static func now() -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f.string(from: Date())
    }
}

extension WCSessionActivationState {
    var probeLabel: String {
        switch self {
        case .notActivated: return "notActivated (0)"
        case .inactive: return "inactive (1)"
        case .activated: return "activated (2)"
        @unknown default: return "unknown (\(rawValue))"
        }
    }
}

// MARK: - UI

struct PhoneProbeView: View {
    @EnvironmentObject private var session: PhoneProbeSession
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("WatchProbe • iPhone (B0 R2-HK)")
                    .font(.system(.title3, design: .monospaced).bold())

                row("Bundle ID", Bundle.main.bundleIdentifier ?? "nil")
                row("WC supported", String(session.supported))
                row("activationState", session.activationState.probeLabel)
                row("isPaired", String(session.isPaired))
                row("isWatchAppInstalled", String(session.isWatchAppInstalled))
                row("isReachable", String(session.isReachable))

                Divider()

                Button {
                    session.sendPing()
                } label: {
                    Text("Enviar Ping Context + Message")
                        .font(.system(.body, design: .monospaced).bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                row("Último Ping", session.lastPingSent)
                row("Último Pong", session.lastPong)
                row("Último erro", session.lastError)
            }
            .padding()
        }
        .onAppear { session.refresh() }
        .onReceive(timer) { _ in session.refresh() }
    }

    private func row(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
        }
    }
}
