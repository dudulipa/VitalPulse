import Foundation

struct PersistenceSnapshot: Sendable {
    let firstLaunchDate: Date
    let launchCount: Int
    let lastManualCheckDate: Date?
}

final class AppPersistence: @unchecked Sendable {
    private enum Keys {
        static let firstLaunchDate = "vitalpulse.a0.firstLaunchDate"
        static let launchCount = "vitalpulse.a0.launchCount"
        static let lastManualCheckDate = "vitalpulse.a0.lastManualCheckDate"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var firstLaunchDate: Date {
        if let stored = defaults.object(forKey: Keys.firstLaunchDate) as? Date {
            return stored
        }
        let now = Date()
        defaults.set(now, forKey: Keys.firstLaunchDate)
        return now
    }

    var launchCount: Int {
        defaults.integer(forKey: Keys.launchCount)
    }

    var lastManualCheckDate: Date? {
        defaults.object(forKey: Keys.lastManualCheckDate) as? Date
    }

    @discardableResult
    func registerLaunch(at date: Date = Date()) -> PersistenceSnapshot {
        if defaults.object(forKey: Keys.firstLaunchDate) == nil {
            defaults.set(date, forKey: Keys.firstLaunchDate)
        }
        let updatedCount = defaults.integer(forKey: Keys.launchCount) + 1
        defaults.set(updatedCount, forKey: Keys.launchCount)
        return snapshot()
    }

    @discardableResult
    func recordManualCheck(at date: Date = Date()) -> PersistenceSnapshot {
        defaults.set(date, forKey: Keys.lastManualCheckDate)
        return snapshot()
    }

    func snapshot() -> PersistenceSnapshot {
        PersistenceSnapshot(
            firstLaunchDate: firstLaunchDate,
            launchCount: launchCount,
            lastManualCheckDate: lastManualCheckDate
        )
    }
}
