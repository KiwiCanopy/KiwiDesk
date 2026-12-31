import Foundation

/// KiwiHub's `desktops` side is `spaces` (#4527,
/// `SpacesSideMigrationTests`): the exact stored call under a `lua`
/// key at any depth, and the name in a `kiwihub` group's
/// `side_order` and `side`. Any other spelling is the user's script
/// and is left alone. Idempotent, so no format floor, but a file
/// reaches it only below the current format.
extension ConfigMigration {
    /// Spelled rather than derived: a historical step keeps naming
    /// what it was written to name.
    static let retiredDesktopsSide = "desktops"
    static let spacesSide = "spaces"
    private static let spacesSideLuaKey = "lua"
    private static let spacesSideGroupKey = "kiwihub"
    private static let spacesSideOrderKey = "side_order"
    private static let spacesSideSwitchKey = "side"

    private static func showCall(_ side: String) -> String {
        "kiwihub.show(\"\(side)\")"
    }

    @Sendable
    static func migratingDesktopsSideOntoSpaces(_ data: Data) -> Data? {
        let needle = Data(retiredDesktopsSide.utf8)
        return surgicallyApplying(
            data,
            gate: { $0.range(of: needle) != nil },
            rewriting: withSpacesSide,
            editing: spacesSideText
        )
    }

    private static func withSpacesSide(_ node: Any) -> (Any, Bool) {
        let (called, didCall) = rewritingValues(
            of: node,
            at: spacesSideLuaKey
        ) {
            $0 as? String == showCall(retiredDesktopsSide)
                ? showCall(spacesSide) : nil
        }
        let (named, didName) = rewritingValues(
            of: called,
            at: spacesSideGroupKey
        ) { ($0 as? [String: Any]).flatMap(renamedSides) }
        return (named, didCall || didName)
    }

    /// A `kiwihub` group with the side renamed, nil where it names
    /// none; a switch already stored for `spaces` keeps its value.
    private static func renamedSides(
        in group: [String: Any]
    ) -> [String: Any]? {
        var out = group
        var changed = false
        if let order = group[spacesSideOrderKey] as? [String],
            order.contains(retiredDesktopsSide)
        {
            out[spacesSideOrderKey] = order.map {
                $0 == retiredDesktopsSide ? spacesSide : $0
            }
            changed = true
        }
        if var switches = group[spacesSideSwitchKey] as? [String: Any],
            let on = switches.removeValue(forKey: retiredDesktopsSide)
        {
            switches[spacesSide] = switches[spacesSide] ?? on
            out[spacesSideSwitchKey] = switches
            changed = true
        }
        return changed ? out : nil
    }

    /// The same edits where they stand; the envelope discards one
    /// that reached a string the walk did not.
    private static func spacesSideText(_ text: String) -> Data? {
        func literal(_ side: String) -> String {
            let call = showCall(side)
                .replacingOccurrences(of: "\"", with: "\\\"")
            return "\"\(call)\""
        }
        var out = text.replacingOccurrences(
            of: literal(retiredDesktopsSide),
            with: literal(spacesSide)
        )
        let lists = [
            "\"\(spacesSideOrderKey)\"\\s*:\\s*\\[[^\\]]*\\]",
            "\"\(spacesSideSwitchKey)\"\\s*:\\s*\\{[^{}]*\\}",
        ]
        for pattern in lists {
            guard
                let range = out.range(
                    of: pattern,
                    options: .regularExpression
                )
            else { continue }
            let list = out[range]
            let renames = list.contains("\"\(retiredDesktopsSide)\"")
            // A key beside its own new name would stand twice.
            if renames, pattern == lists[1],
                list.contains("\"\(spacesSide)\"")
            {
                return nil
            }
            out.replaceSubrange(
                range,
                with: list.replacingOccurrences(
                    of: "\"\(retiredDesktopsSide)\"",
                    with: "\"\(spacesSide)\""
                )
            )
        }
        return out.data(using: .utf8)
    }
}
