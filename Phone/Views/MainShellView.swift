import SwiftUI

struct MainShellView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            GlobalHeaderView(appState: appState)

            ScrollView {
                activeTabContent
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.vertical, Theme.Spacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.Colors.background)
            .refreshable {
                await appState.refreshCurrentTab()
            }

            BottomDockView(selectedTab: $appState.selectedTab)
        }
        .background(Theme.Colors.background.ignoresSafeArea())
        .sheet(isPresented: $appState.isProfileSheetPresented) {
            ProfileSheetView(appState: appState)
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
