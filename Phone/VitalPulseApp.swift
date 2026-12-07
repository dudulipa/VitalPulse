import SwiftUI

@main
struct VitalPulseApp: App {
    @State private var appState: AppState

    @MainActor
    init() {
        let persistence = AppPersistence()
        persistence.registerLaunch()
        let state = AppState(persistence: persistence)
        _appState = State(initialValue: state)
        // Fase B1: WCSessionDelegate singleton retido desde a subida do app (inclusive lançamento em background).
        state.connectWatchSync()
    }

    var body: some Scene {
        WindowGroup {
            MainShellView(appState: appState)
                .environment(\.vitalTheme, appState.themePalette)
                .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
        }
    }
}
