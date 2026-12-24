import SwiftUI

/// App nativo do Apple Watch (UI v4 — 3 páginas full-screen na Digital Crown + Drill-Down de Histórico + Stress 24h).
/// Dados vêm exclusivamente do iPhone via WatchConnectivity; check-in volta por `sendMessage` / `transferUserInfo`.
/// Argumentos de lançamento (CI): `-useMockData`,
/// `-watchScreen <dashboard|monitor|history_sleep|stress_detail|checkin|battery_detail>`, `-watchInitialPage <0...2>`,
/// `-watchMockBattery <0...100>`, `-watchMockStress <0...100>`,
/// `-watchMockEdgeState <calibrating|disconnected|waiting>`, `-watchScrollTo <hooper|save>` e
/// `-watchDynamicType <xxxLarge|accessibility1|...>`.
@main
struct VitalPulseWatchApp: App {
    // Referência forte permanente ao WCSessionDelegate desde a subida do app.
    @StateObject private var syncManager = WatchSyncManager.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            WatchRootDashboardView(initialScreen: syncManager.initialScreen, initialPage: syncManager.initialPage)
                .environmentObject(syncManager)
                .environment(\.watchVisualTheme, syncManager.visualTheme)
                .modifier(MockDynamicTypeOverride(size: syncManager.mockDynamicTypeSize))
                .onChange(of: scenePhase) { _, phase in
                    // Pulso levantado num dia novo / dado antigo: pede o snapshot atual ao iPhone.
                    if phase == .active {
                        syncManager.refreshIfStale()
                    }
                }
        }
        .backgroundTask(.watchConnectivity) {
            await WatchSyncManager.shared.finishPendingDeliveries()
        }
    }
}

/// Força o Dynamic Type apenas em `-useMockData` (auditoria de truncamento no CI).
private struct MockDynamicTypeOverride: ViewModifier {
    let size: DynamicTypeSize?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let size {
            content.dynamicTypeSize(size)
        } else {
            content
        }
    }
}
