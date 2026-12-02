import SwiftUI

struct MainShellView: View {
    @Bindable var appState: AppState
    @State private var assistant = HealthAssistant()

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                TopNavigationBarView(appState: appState)

                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                        BodyBatteryHeroView(appState: appState)
                        activeTabContent
                    }
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.top, Theme.Spacing.xs)
                    .padding(.bottom, Theme.Sizes.floatingDockSafeBottomPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(Theme.Colors.background)
                .refreshable {
                    await appState.refreshCurrentTab()
                }
            }

            BottomDockView(selectedTab: $appState.selectedTab)
        }
        .background(Theme.Colors.background.ignoresSafeArea())
        .sheet(isPresented: $appState.isProfileSheetPresented) {
            ProfileSheetView(appState: appState, assistant: assistant)
        }
        .sheet(isPresented: $appState.isReadinessSheetPresented) {
            ReadinessSheetView(appState: appState)
        }
        .sheet(isPresented: $appState.isAssistantSheetPresented) {
            AssistantSheetView(appState: appState, assistant: assistant)
        }
        .sheet(item: $appState.activeHistoryRequest) { request in
            MetricHistoryModalView(appState: appState, request: request)
        }
        .onChange(of: appState.reloadKey) { _, _ in
            appState.triggerDayLoad()
        }
        .task {
            appState.triggerDayLoad()
        }
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch appState.selectedTab {
        case .vitals:
            VitalsView(appState: appState)
        case .journal:
            JournalView(appState: appState)
        case .timeline:
            TimelineView(appState: appState)
        case .stress:
            StressView(appState: appState)
        case .activity:
            ActivityView(appState: appState)
        }
    }
}
