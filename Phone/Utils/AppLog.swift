import Foundation
import os

/// Categorias de log do iPhone. Dia, nível e qualquer valor de saúde só com `privacy: .private`.
enum AppLog {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "VitalPulse"

    static let healthKit = Logger(subsystem: subsystem, category: "HealthKit")
    static let battery = Logger(subsystem: subsystem, category: "Battery")
    static let stress = Logger(subsystem: subsystem, category: "Stress")
    static let watchSync = Logger(subsystem: subsystem, category: "WatchSync")
    static let performance = Logger(subsystem: subsystem, category: "Performance")
    static let storage = Logger(subsystem: subsystem, category: "Storage")
    static let assistant = Logger(subsystem: subsystem, category: "Assistant")
}
