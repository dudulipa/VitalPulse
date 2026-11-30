import SwiftUI

@main
struct VitalPulseApp: App {
    private let persistence: AppPersistence
    private let initialUseMock: Bool

    init() {
        let appPersistence = AppPersistence()
        appPersistence.registerLaunch()
        self.persistence = appPersistence
        self.initialUseMock = ProcessInfo.processInfo.arguments.contains("-useMockData")
    }

    var body: some Scene {
        WindowGroup {
            ContentView(
                persistence: persistence,
                initialUseMock: initialUseMock
            )
        }
    }
}
