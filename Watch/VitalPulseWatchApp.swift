import SwiftUI

/// App nativo do Apple Watch (Fase B1). Dados vêm exclusivamente do iPhone via WatchConnectivity.
/// Argumentos de lançamento (CI): `-useMockData` e `-watchPage <battery|vitals|stress>`.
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
