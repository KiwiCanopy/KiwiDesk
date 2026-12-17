import Foundation
import KiwiDeskCore

/// Whether this Mac still owes setup's ⌘⇥ question (#3952): owed by
/// a first run alone, and settled by its answer or by the tour's
/// end, so nobody already using KiwiDesk is asked.
enum SwitcherQuestion {
    static let key = "onboarding.switcherOwed"

    static func isOwed(_ defaults: UserDefaults = AppDefaults.store) -> Bool {
        defaults.bool(forKey: key)
    }

    static func owe(_ defaults: UserDefaults = AppDefaults.store) {
        defaults.set(true, forKey: key)
    }

    static func settle(_ defaults: UserDefaults = AppDefaults.store) {
        defaults.removeObject(forKey: key)
    }
}
