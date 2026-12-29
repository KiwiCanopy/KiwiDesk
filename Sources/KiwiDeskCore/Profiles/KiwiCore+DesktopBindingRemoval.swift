import Foundation

/// `unbind_profile_from_desktop` (#4360), `bind_profile_to_desktop`'s
/// other half: the runtime map alone, so a reload brings back what
/// Settings or `init.lua` binds.
extension KiwiCore {
    /// What an unbind drops from a Desktop's record.
    private enum UnbindScope {
        case all
        /// The entries of one count for all its screen setups, as the
        /// Desktops card's picker clears them.
        case count(Int)
        case setup([String])
    }

    /// `unbind_profile_from_desktop(desktop [, count | screen…])`.
    /// The live profile stays until the next Desktop switch: an
    /// unbind loads nothing.
    func unbindProfileFromDesktop(
        _ args: [JSONValue]
    ) -> CommandResponse {
        guard let number = args.first?.intValue, number >= 1 else {
            return .fail("expected Desktop number (1-based)")
        }
        guard let scope = Self.unbindScope(args.dropFirst()) else {
            return .fail(
                "expected a screen count or screen fingerprints "
                    + "(see list_monitors)"
            )
        }
        var removed = false
        for key in bindingKeys(ofDesktop: number) {
            guard var binding = desktopBindings[key] else { continue }
            let before = binding
            let empty: Bool
            switch scope {
            case .all: empty = true
            case .count(let count): empty = binding.unbind(count: count)
            case .setup(let setup): empty = binding.unbind(setup: setup)
            }
            guard empty || binding != before else { continue }
            desktopBindings[key] = empty ? nil : binding
            removed = true
        }
        return removed
            ? .ok() : .fail("Desktop \(number) has no such binding")
    }

    private static func unbindScope(
        _ args: ArraySlice<JSONValue>
    ) -> UnbindScope? {
        guard let first = args.first else { return .all }
        if let count = first.intValue {
            return args.count == 1 && count >= 1 ? .count(count) : nil
        }
        let setup = args.compactMap(\.stringValue)
        guard setup.count == args.count, !setup.contains("") else {
            return nil
        }
        return .setup(setup)
    }

    /// Every key Desktop `number`'s record can be filed under: both
    /// of a Desktop the topology shows, else those of the absent
    /// Desktops last seen at that number.
    private func bindingKeys(ofDesktop number: Int) -> [DesktopKey] {
        let snapshot = stampedDesktopSnapshot()
        if let desktop = snapshot.space(numbered: number) {
            return snapshot.keys(of: desktop.id)
        }
        // The snapshot renumbered every shown Desktop's record.
        return desktopBindings.filter { $0.value.desktop == number }
            .map(\.key)
    }
}
