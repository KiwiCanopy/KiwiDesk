import Foundation
import KiwiDeskCore

/// How one Settings or status menu action answers the parity rule
/// (`docs/design-decisions.md` ▸ *What the GUI can do, the CLI can
/// do*, #4188). `ActionVerbParityTests` holds the maps built of it.
enum ActionRoute {
    /// The dispatched verb that makes the same change.
    case verb(String)
    case exempt(ExemptClass, reason: String)
    /// No verb yet: the issue that owes it, and the verb, or the
    /// argument an existing verb still lacks.
    case gap(issue: Int, verb: String, argument: String? = nil)
    /// A scanned name that is no action of the user's.
    case notAnAction(reason: String)

    /// The entry's classes that name no verb. Draft editing is not
    /// here: it exempts the draft, never the change, so its action
    /// takes `.verb` or `.gap`.
    enum ExemptClass {
        case presentation
        case outsideConsent
        case ruledOut
    }

    var isGap: Bool {
        if case .gap = self { return true }
        return false
    }

    /// What is wrong with this route, nil while it holds.
    var fault: String? {
        switch self {
        case .verb(let verb):
            return Self.isDispatched(verb)
                ? nil : "\(verb) is not a dispatched verb"
        case .exempt(_, let reason), .notAnAction(let reason):
            return reason.isEmpty ? "gives no reason" : nil
        case .gap(let issue, let verb, let argument):
            guard issue > 0 else { return "names no issue" }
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
