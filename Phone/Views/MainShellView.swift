import Combine
import SwiftUI
import UIKit

struct MainShellView: View {
    @Bindable var appState: AppState
    @State private var assistant = HealthAssistant()
    @Environment(\.scenePhase) private var scenePhase

    private var theme: ThemePalette {
        appState.themePalette
    }

    var body: some View {
        rootTabView
            .environment(\.vitalTheme, appState.themePalette)
            .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
            .sheet(isPresented: $appState.isActivityStatusSheetPresented) {
                ActivityStatusSheetView(appState: appState)
                    .environment(\.vitalTheme, appState.themePalette)
                    .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
            }
            .sheet(isPresented: $appState.isBodyBatteryDetailPresented) {
                BodyBatteryDetailView(appState: appState)
                    .environment(\.vitalTheme, appState.themePalette)
                    .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
            }
            .sheet(isPresented: $appState.isProfileSheetPresented) {
                ProfileSheetView(appState: appState, assistant: assistant)
                    .environment(\.vitalTheme, appState.themePalette)
                    .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
            }
            .sheet(isPresented: $appState.isReadinessSheetPresented) {
                ReadinessSheetView(appState: appState)
                    .environment(\.vitalTheme, appState.themePalette)
                    .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
            }
            .sheet(isPresented: $appState.isAssistantSheetPresented) {
                AssistantChatView(appState: appState, assistant: assistant)
                    .environment(\.vitalTheme, appState.themePalette)
                    .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
            }
            .sheet(item: $appState.activeHistoryRequest) { request in
                MetricHistoryModalView(appState: appState, request: request)
                    .environment(\.vitalTheme, appState.themePalette)
                    .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
            }
            .onChange(of: appState.reloadKey) { _, _ in
                appState.triggerDayLoad()
            }
            // No iOS a volta do background passa por .inactive (background → inactive → active): a regra
            // antiga `old == .background && new == .active` nunca casava e Hoje não atualizava sozinho.
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    appState.sceneDidBecomeActive()
                } else {
                    appState.sceneDidLeaveActive()
                }
            }
            .onChange(of: appState.selectedTab) { _, _ in
                appState.tabDidChange()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                appState.handleDayChange()
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
                appState.handleDayChange()
            }
            .task {
                // `onChange(of: scenePhase)` não dispara para o valor inicial do boot.
                if scenePhase == .active {
                    appState.sceneDidBecomeActive()
                } else {
                    appState.triggerDayLoad()
                }
            }
    }

    // MARK: - 4-Tab Native Liquid Glass Dock (`Home` | `Biology` | `Stress` | `Activity`)

    private func canUsePixelTabIcon(_ asset: PixelAsset) -> Bool {
        theme.isEightBit && UIImage(named: asset.rawValue) != nil
    }

    @ViewBuilder
    private var rootTabView: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            TabView(selection: $appState.selectedTab) {
                if canUsePixelTabIcon(.tabHome) {
                    Tab("Home", image: PixelAsset.tabHome.rawValue, value: VitalTab.home) {
                        homeScrollPage
                    }
                } else {
                    Tab("Home", systemImage: "house.fill", value: VitalTab.home) {
                        homeScrollPage
                    }
                }

                if canUsePixelTabIcon(.tabBiology) {
                    Tab("Biology", image: PixelAsset.tabBiology.rawValue, value: VitalTab.biology) {
                        BiologyView(appState: appState)
                    }
                } else {
                    Tab("Biology", systemImage: "figure.mind.and.body", value: VitalTab.biology) {
                        BiologyView(appState: appState)
                    }
                }

                if canUsePixelTabIcon(.tabStress) {
                    Tab("Stress", image: PixelAsset.tabStress.rawValue, value: VitalTab.stress) {
                        StressView(appState: appState)
                    }
                } else {
                    Tab("Stress", systemImage: "waveform.path.ecg", value: VitalTab.stress) {
                        StressView(appState: appState)
                    }
                }

                if canUsePixelTabIcon(.tabActivity) {
                    Tab("Activity", image: PixelAsset.tabActivity.rawValue, value: VitalTab.activity) {
                        standardTabScrollPage { ActivityView(appState: appState, assistant: assistant) }
                    }
                } else {
                    Tab("Activity", systemImage: "figure.run", value: VitalTab.activity) {
                        standardTabScrollPage { ActivityView(appState: appState, assistant: assistant) }
                    }
                }
            }
            .tint(theme.accent)
            .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            legacyTabView
        }
        #else
        legacyTabView
        #endif
    }

    private var legacyTabView: some View {
        TabView(selection: $appState.selectedTab) {
            homeScrollPage
                .tabItem {
                    if canUsePixelTabIcon(.tabHome) {
                        Label("Home", image: PixelAsset.tabHome.rawValue)
                    } else {
                        Label("Home", systemImage: "house.fill")
                    }
                }
                .tag(VitalTab.home)

            BiologyView(appState: appState)
                .tabItem {
                    if canUsePixelTabIcon(.tabBiology) {
                        Label("Biology", image: PixelAsset.tabBiology.rawValue)
                    } else {
                        Label("Biology", systemImage: "figure.mind.and.body")
                    }
                }
                .tag(VitalTab.biology)

            StressView(appState: appState)
                .tabItem {
                    if canUsePixelTabIcon(.tabStress) {
                        Label("Stress", image: PixelAsset.tabStress.rawValue)
                    } else {
                        Label("Stress", systemImage: "waveform.path.ecg")
                    }
                }
                .tag(VitalTab.stress)

            standardTabScrollPage { ActivityView(appState: appState, assistant: assistant) }
                .tabItem {
                    if canUsePixelTabIcon(.tabActivity) {
                        Label("Activity", image: PixelAsset.tabActivity.rawValue)
                    } else {
                        Label("Activity", systemImage: "figure.run")
                    }
                }
                .tag(VitalTab.activity)
        }
        .tint(theme.accent)
    }

    /// ScrollView edge-to-edge para a aba `Home` editorial (cabeçalho próprio com Data + Activity Status + Perfil).
    private var homeScrollPage: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                HomeView(appState: appState)
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.top, Theme.Spacing.xs)
                    .padding(.bottom, Theme.Sizes.nativeTabScrollBottomPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background { VitalScreenBackground() }
            .refreshable {
                await appState.refreshCurrentTab()
            }
            .onChange(of: appState.computedSummary?.dayKey) { _, newVal in
                if newVal != nil && appState.shouldScrollHomeToMonitor {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            proxy.scrollTo("health_monitor_section", anchor: .top)
                        }
                        appState.shouldScrollHomeToMonitor = false
                    }
                }
            }
        }
    }

    /// ScrollView edge-to-edge passando por trás da TabView Liquid Glass nativa para `Stress` e `Activity`.
    private func standardTabScrollPage<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            content()
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.top, Theme.Spacing.xs)
                .padding(.bottom, Theme.Sizes.nativeTabScrollBottomPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            TopNavigationBarView(appState: appState)
        }
        .background { VitalScreenBackground() }
        .refreshable {
            await appState.refreshCurrentTab()
        }
    }
}
