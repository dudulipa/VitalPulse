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
            .vitalAppearance(appState.selectedTheme)
            .sheet(isPresented: $appState.isActivityStatusSheetPresented) {
                ActivityStatusSheetView(appState: appState)
                    .vitalAppearance(appState.selectedTheme, scene: .home)
            }
            .sheet(isPresented: $appState.isDatePickerSheetPresented) {
                DayPickerSheet(appState: appState)
                    .vitalAppearance(appState.selectedTheme, scene: selectedScene)
            }
            .sheet(isPresented: $appState.isBodyBatteryDetailPresented) {
                BodyBatteryDetailView(appState: appState)
                    .vitalAppearance(appState.selectedTheme, scene: .home)
            }
            .sheet(isPresented: $appState.isProfileSheetPresented) {
                ProfileSheetView(appState: appState, assistant: assistant)
                    .vitalAppearance(appState.selectedTheme, scene: .home)
            }
            .sheet(isPresented: $appState.isAssistantSheetPresented) {
                AssistantChatView(appState: appState, assistant: assistant)
                    .vitalAppearance(appState.selectedTheme)
            }
            .sheet(item: $appState.activeHistoryRequest) { request in
                MetricHistoryModalView(appState: appState, request: request)
                    .vitalAppearance(appState.selectedTheme, scene: selectedScene)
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

    // MARK: - Abas (Hoje | Biologia | Stress | Atividade), cada uma com a cor da sua cena

    private func canUsePixelTabIcon(_ asset: PixelAsset) -> Bool {
        theme.isEightBit && UIImage(named: asset.rawValue) != nil
    }

    @ViewBuilder
    private var rootTabView: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            TabView(selection: $appState.selectedTab) {
                if canUsePixelTabIcon(.tabHome) {
                    Tab("Hoje", image: PixelAsset.tabHome.rawValue, value: VitalTab.home) {
                        homePage
                    }
                } else {
                    Tab("Hoje", systemImage: "house.fill", value: VitalTab.home) {
                        homePage
                    }
                }

                if canUsePixelTabIcon(.tabBiology) {
                    Tab("Biologia", image: PixelAsset.tabBiology.rawValue, value: VitalTab.biology) {
                        biologyPage
                    }
                } else {
                    Tab("Biologia", systemImage: "figure.mind.and.body", value: VitalTab.biology) {
                        biologyPage
                    }
                }

                if canUsePixelTabIcon(.tabStress) {
                    Tab("Stress", image: PixelAsset.tabStress.rawValue, value: VitalTab.stress) {
                        stressPage
                    }
                } else {
                    Tab("Stress", systemImage: "waveform.path.ecg", value: VitalTab.stress) {
                        stressPage
                    }
                }

                if canUsePixelTabIcon(.tabActivity) {
                    Tab("Atividade", image: PixelAsset.tabActivity.rawValue, value: VitalTab.activity) {
                        activityPage
                    }
                } else {
                    Tab("Atividade", systemImage: "figure.run", value: VitalTab.activity) {
                        activityPage
                    }
                }
            }
            .tint(theme.live(selectedScene).accent)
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
            homePage
                .tabItem {
                    if canUsePixelTabIcon(.tabHome) {
                        Label("Hoje", image: PixelAsset.tabHome.rawValue)
                    } else {
                        Label("Hoje", systemImage: "house.fill")
                    }
                }
                .tag(VitalTab.home)

            biologyPage
                .tabItem {
                    if canUsePixelTabIcon(.tabBiology) {
                        Label("Biologia", image: PixelAsset.tabBiology.rawValue)
                    } else {
                        Label("Biologia", systemImage: "figure.mind.and.body")
                    }
                }
                .tag(VitalTab.biology)

            stressPage
                .tabItem {
                    if canUsePixelTabIcon(.tabStress) {
                        Label("Stress", image: PixelAsset.tabStress.rawValue)
                    } else {
                        Label("Stress", systemImage: "waveform.path.ecg")
                    }
                }
                .tag(VitalTab.stress)

            activityPage
                .tabItem {
                    if canUsePixelTabIcon(.tabActivity) {
                        Label("Atividade", image: PixelAsset.tabActivity.rawValue)
                    } else {
                        Label("Atividade", systemImage: "figure.run")
                    }
                }
                .tag(VitalTab.activity)
        }
        .tint(theme.live(selectedScene).accent)
    }

    // MARK: - Páginas

    private var stressScene: LiveScene { .stress(appState.heroStressReading?.classification.mood) }

    private var selectedScene: LiveScene {
        switch appState.selectedTab {
        case .home: return .home
        case .biology: return .biology
        case .stress: return stressScene
        case .activity: return .activity
        }
    }

    private var homePage: some View {
        ScrollViewReader { proxy in
            HomeView(appState: appState)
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
        .environment(\.vitalTheme, theme.live(.home))
    }

    private var biologyPage: some View {
        BiologyView(appState: appState)
            .environment(\.vitalTheme, theme.live(.biology))
    }

    private var stressPage: some View {
        StressView(appState: appState)
            .environment(\.vitalTheme, theme.live(stressScene))
    }

    private var activityPage: some View {
        ActivityView(appState: appState, assistant: assistant)
            .environment(\.vitalTheme, theme.live(.activity))
    }
}
