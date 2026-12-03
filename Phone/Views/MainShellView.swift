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
                AssistantSheetView(appState: appState, assistant: assistant)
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

    @ViewBuilder
    private var rootTabView: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            TabView(selection: $appState.selectedTab) {
                Tab("Vitals", systemImage: "heart.text.square.fill", value: VitalTab.vitals) {
                    tabScrollPage { VitalsView(appState: appState) }
                }
                Tab("Journal", systemImage: "book.closed", value: VitalTab.journal) {
                    tabScrollPage { JournalView(appState: appState) }
                }
                Tab("Timeline", systemImage: "waveform.path", value: VitalTab.timeline) {
                    tabScrollPage { TimelineView(appState: appState) }
                }
                Tab("Stress", systemImage: "waveform.path.ecg", value: VitalTab.stress) {
                    tabScrollPage { StressView(appState: appState) }
                }
                Tab("Activity", systemImage: "figure.run", value: VitalTab.activity) {
                    tabScrollPage { ActivityView(appState: appState) }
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
            tabScrollPage { VitalsView(appState: appState) }
                .tabItem { Label("Vitals", systemImage: "heart.text.square.fill") }
                .tag(VitalTab.vitals)

            tabScrollPage { JournalView(appState: appState) }
                .tabItem { Label("Journal", systemImage: "book.closed") }
                .tag(VitalTab.journal)

            tabScrollPage { TimelineView(appState: appState) }
                .tabItem { Label("Timeline", systemImage: "waveform.path") }
                .tag(VitalTab.timeline)

            tabScrollPage { StressView(appState: appState) }
                .tabItem { Label("Stress", systemImage: "waveform.path.ecg") }
                .tag(VitalTab.stress)

            tabScrollPage { ActivityView(appState: appState) }
                .tabItem { Label("Activity", systemImage: "figure.run") }
                .tag(VitalTab.activity)
        }
        .tint(theme.accent)
    }

    /// ScrollView edge-to-edge passando por trás da TabView Liquid Glass nativa (sem recortes sólidos embaixo),
    /// mantendo o arco da Bateria Corporal acompanhando o scroll e a barra superior flutuante em vidro líquido.
    private func tabScrollPage<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                BodyBatteryHeroView(appState: appState)
                content()
            }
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
