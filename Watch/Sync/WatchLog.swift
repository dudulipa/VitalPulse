import Foundation
import os

/// Log do relógio: falhas de sync/cache sem conteúdo do payload em texto aberto.
enum WatchLog {
    static let sync = Logger(subsystem: Bundle.main.bundleIdentifier ?? "VitalPulseWatch", category: "WatchSync")
}
