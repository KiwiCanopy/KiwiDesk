import Foundation
import KiwiDeskCore

/// How one Settings or status menu action answers the parity rule
/// (`docs/design-decisions.md` ▸ *What the GUI can do, the CLI can
/// do*, #4188). `ActionVerbParityTests` holds the maps built of it.
enum ActionRoute {
    /// The dispatched verb that makes the same change.
    case verb(String)
    case exempt(ExemptClass, reason: String)
    /// No verb yet: the planned one, or the argument an existing
    /// verb still lacks. `ActionRoutes.owed` has its issue.
    case gap(String, argument: String? = nil)
    /// A scanned name that is no action of the user's.
    case notAnAction(reason: String)

    /// The entry's classes that name no verb. Draft editing is not
    /// here: it exempts the draft, never the change, so its action
    /// takes `.verb` or `.gap`.
    enum ExemptClass {
        case presentation
        case outsideConsent
        /// The entry's fourth class: a ruling keeps the act by hand.
        case ruledOut
    }

    /// The `ActionRoutes.owed` key of a gap, nil for the rest.
    var owes: String? {
        guard case .gap(let verb, let argument) = self else { return nil }
        return argument.map { "\(verb) \($0)" } ?? verb
    }

    /// What is wrong with this route, nil while it holds.
    var fault: String? {
        switch self {
        case .verb(let verb):
            return Self.isDispatched(verb)
                ? nil : "\(verb) is not a dispatched verb"
        case .exempt(_, let reason), .notAnAction(let reason):
            return reason.isEmpty ? "gives no reason" : nil
        case .gap(let verb, let argument):
            if argument != nil, !Self.isDispatched(verb) {
                return "\(verb) is not a dispatched verb"
            }
            return Self.hasShipped(verb, argument)
                ? "\(verb) has shipped: make this a .verb" : nil
        }
    }

    private static func isDispatched(_ verb: String) -> Bool {
        APIReference.dispatchable.contains(verb)
            && !APIReference.luaOnly.contains(verb)
    }

    private static func hasShipped(
        _ verb: String,
        _ argument: String?
    ) -> Bool {
        guard isDispatched(verb) else { return false }
        guard let argument else { return true }
        return APIReference.entry(named: verb)?.record.arguments
            .contains { $0.name == argument } ?? false
    }
}
