import SwiftUI

@main
struct VitalPulseApp: App {
    @State private var appState: AppState

    @MainActor
    init() {
        let persistence = AppPersistence()
        persistence.registerLaunch()
        _appState = State(initialValue: AppState(persistence: persistence))
    }

    var body: some Scene {
        WindowGroup {
            MainShellView(appState: appState)
        }
    }
}
