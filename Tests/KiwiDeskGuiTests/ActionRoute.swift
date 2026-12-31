import Foundation
import KiwiDeskCore

/// How one Settings or status menu action answers the parity rule
/// (`docs/design-decisions.md` ▸ *What the GUI can do, the CLI can
/// do*, #4188). `ActionVerbParityTests` holds the maps built of it.
enum ActionRoute {
    /// The dispatched verb that makes the same change.
    case verb(String)
    case exempt(ExemptClass, reason: String)
    /// A scanned name that is no action of the user's.
    case notAnAction(reason: String)

    /// The entry's classes that name no verb. Draft editing is not
    /// here: it exempts the draft, never the change, so its action
    /// takes `.verb`.
    enum ExemptClass {
        case presentation
        case outsideConsent
        /// The entry's fourth class: a ruling keeps the act by hand.
        case ruledOut
    }

    /// What is wrong with this route, nil while it holds.
    var fault: String? {
        switch self {
        case .verb(let verb):
            return Self.isDispatched(verb)
                ? nil : "\(verb) is not a dispatched verb"
        case .exempt(_, let reason), .notAnAction(let reason):
            return reason.isEmpty ? "gives no reason" : nil
        }
    }

    private static func isDispatched(_ verb: String) -> Bool {
        APIReference.dispatchable.contains(verb)
            && !APIReference.luaOnly.contains(verb)
    }
}
