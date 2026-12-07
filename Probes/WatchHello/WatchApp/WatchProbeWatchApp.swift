// Fase B0 — Rodada 2: tela diagnóstica no Apple Watch + leitura HealthKit local (somente healthkit).
import SwiftUI
import WatchConnectivity
import HealthKit

@main
struct WatchProbeWatchApp: App {
    // Referência forte permanente ao delegate do WCSession.
    @StateObject private var session = WatchProbeSession.shared
    @StateObject private var health = WatchHealthProbe.shared

    var body: some Scene {
        WindowGroup {
            WatchProbeView()
                .environmentObject(session)
                .environmentObject(health)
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

// MARK: - HealthKit (Rodada 2: leitura local no watchOS)

@MainActor
final class WatchHealthProbe: ObservableObject {
    static let shared = WatchHealthProbe()

    @Published var available = HKHealthStore.isHealthDataAvailable()
    @Published var steps = "—"
    @Published var heartRate = "—"
    @Published var status = "—"
    @Published var busy = false

    private let store = HKHealthStore()
    private let stepType = HKQuantityType(.stepCount)
    private let hrType = HKQuantityType(.heartRate)

    private init() {}

    func readNow() {
        guard !busy else { return }
        guard HKHealthStore.isHealthDataAvailable() else {
            status = "HealthKit indisponível"
            return
        }
        busy = true
        status = "Solicitando permissão…"
        Task {
            defer { busy = false }
            do {
                try await store.requestAuthorization(toShare: [], read: [stepType, hrType])
                status = "Lendo…"
                async let s = todaySteps()
                async let h = latestHeartRate()
                steps = try await s
                heartRate = try await h
                status = "OK @ \(WatchClock.now())"
            } catch {
                status = Self.describe(error)
            }
        }
    }

    private func todaySteps() async throws -> String {
        let start = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: HKSamplePredicate.quantitySample(type: stepType, predicate: predicate),
            options: .cumulativeSum
        )
        let result = try await descriptor.result(for: store)
        let value = result?.sumQuantity()?.doubleValue(for: .count()) ?? 0
        return "\(Int(value)) passos"
    }

    private func latestHeartRate() async throws -> String {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: hrType)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        guard let sample = try await descriptor.result(for: store).first else {
            return "sem amostras"
        }
        let bpm = sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        let f = DateFormatter()
        f.dateFormat = "dd/MM HH:mm"
        return "\(Int(bpm.rounded())) bpm @ \(f.string(from: sample.endDate))"
    }

    private static func describe(_ error: Error) -> String {
        if let hk = error as? HKError {
            switch hk.code {
            case .errorDatabaseInaccessible:
                return "Banco inacessível (Watch bloqueado?) — desbloqueie no pulso e tente de novo"
            case .errorAuthorizationDenied:
                return "errorAuthorizationDenied"
            case .errorAuthorizationNotDetermined:
                return "errorAuthorizationNotDetermined"
            case .errorHealthDataUnavailable:
                return "errorHealthDataUnavailable"
            default:
                return "HKError \(hk.code.rawValue): \(hk.localizedDescription)"
            }
        }
        let ns = error as NSError
        return "\(ns.domain) \(ns.code): \(ns.localizedDescription)"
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
    @EnvironmentObject private var health: WatchHealthProbe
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

                Divider()

                Button(health.busy ? "Lendo HealthKit…" : "Ler HealthKit no Pulso") {
                    health.readNow()
                }
                .disabled(health.busy)
                .font(.system(.footnote, design: .monospaced).bold())

                row("HK disponível:", String(health.available))
                row("Passos hoje:", health.steps)
                row("Última FC:", health.heartRate)
                row("HK status:", health.status)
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
