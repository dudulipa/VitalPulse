import SwiftUI

/// App nativo do Apple Watch (Fases B1/B2). Dados vêm exclusivamente do iPhone via WatchConnectivity;
/// o check-in do pulso volta ao iPhone por `sendMessage` / `transferUserInfo`.
/// Argumentos de lançamento (CI): `-useMockData`, `-watchPage <battery|vitals|stress|checkin>`,
/// `-watchMockEdgeState <calibrating|disconnected|waiting>`, `-watchScrollTo <hooper|save>` e
/// `-watchDynamicType <xxxLarge|accessibility1|...>` (o `simctl ui content_size` não chega ao watchOS).
@main
struct VitalPulseWatchApp: App {
    // Referência forte permanente ao WCSessionDelegate desde a subida do app.
    @StateObject private var syncManager = WatchSyncManager.shared

    var body: some Scene {
        WindowGroup {
            WatchRootPagerView(initialPage: syncManager.initialPage)
                .environmentObject(syncManager)
                .modifier(MockDynamicTypeOverride(size: syncManager.mockDynamicTypeSize))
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
