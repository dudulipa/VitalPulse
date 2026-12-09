import SwiftUI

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
            .onChange(of: scenePhase) { oldPhase, newPhase in
                if oldPhase == .background && newPhase == .active {
                    appState.triggerDayLoad(force: appState.isToday)
                }
            }
            .task {
                appState.triggerDayLoad()
            }
    }

    // MARK: - 4-Tab Native Liquid Glass Dock (`Home` | `Biology` | `Stress` | `Activity`)

    @ViewBuilder
    private var rootTabView: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            TabView(selection: $appState.selectedTab) {
                Tab("Home", systemImage: "house.fill", value: VitalTab.home) {
                    homeScrollPage
                }
                Tab("Biology", systemImage: "figure.mind.and.body", value: VitalTab.biology) {
                    BiologyView(appState: appState)
                }
                Tab("Stress", systemImage: "waveform.path.ecg", value: VitalTab.stress) {
                    standardTabScrollPage { StressView(appState: appState) }
                }
                Tab("Activity", systemImage: "figure.run", value: VitalTab.activity) {
                    standardTabScrollPage { ActivityView(appState: appState) }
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
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(VitalTab.home)

            BiologyView(appState: appState)
                .tabItem { Label("Biology", systemImage: "figure.mind.and.body") }
                .tag(VitalTab.biology)

            standardTabScrollPage { StressView(appState: appState) }
                .tabItem { Label("Stress", systemImage: "waveform.path.ecg") }
                .tag(VitalTab.stress)

            standardTabScrollPage { ActivityView(appState: appState) }
                .tabItem { Label("Activity", systemImage: "figure.run") }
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
            .background(theme.background.ignoresSafeArea())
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
        .background(theme.background.ignoresSafeArea())
        .refreshable {
            await appState.refreshCurrentTab()
        }
    }
}
