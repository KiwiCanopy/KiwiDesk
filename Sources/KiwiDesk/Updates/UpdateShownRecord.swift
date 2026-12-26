import Foundation
import KiwiDeskCore

/// Which offered version this Mac has already shown (#4305), so it
/// takes the icon's first click and its dot once. Apart from
/// `WhatsNewRecord`: seeing an offer is not reading its notes.
struct UpdateShownRecord {
    static let key = "updates.shownOfferVersion"

    let defaults: UserDefaults

    init(_ defaults: UserDefaults = AppDefaults.store) {
        self.defaults = defaults
    }

    func holds(_ build: String) -> Bool {
        defaults.string(forKey: Self.key) == build
    }

    func mark(_ build: String) {
        defaults.set(build, forKey: Self.key)
    }
}
