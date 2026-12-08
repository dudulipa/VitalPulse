import SwiftUI

/// App nativo do Apple Watch (Fases B1/B2). Dados vêm exclusivamente do iPhone via WatchConnectivity;
/// o check-in do pulso volta ao iPhone por `sendMessage` / `transferUserInfo`.
/// Argumentos de lançamento (CI): `-useMockData`, `-watchPage <battery|vitals|stress|checkin>`,
/// `-watchMockEdgeState <calibrating|disconnected|waiting>` e `-watchScrollTo <hooper|save>`.
@main
struct VitalPulseWatchApp: App {
    // Referência forte permanente ao WCSessionDelegate desde a subida do app.
    @StateObject private var syncManager = WatchSyncManager.shared

    var body: some Scene {
        WindowGroup {
            WatchRootPagerView(initialPage: syncManager.initialPage)
                .environmentObject(syncManager)
        }
    }
}
