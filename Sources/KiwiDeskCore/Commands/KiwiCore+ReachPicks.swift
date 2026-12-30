import Foundation

/// The two picks of `set_reach` that are no value of a table: a
/// shortcut, through the encode its page's Save makes, and a layer.
extension KiwiCore {
    static func pickShortcut(
        _ spelled: String,
        _ layer: String,
        _ ask: ReachAsk,
        _ snapshot: inout RuleReachSnapshot
    ) -> Result<ReachStanding, ShortcutRefusal> {
        func refuse(_ reason: String) -> Result<ReachStanding, ShortcutRefusal>
        {
            .failure(ShortcutRefusal(reason: reason))
        }
        let table = snapshot.keyLayers
        guard let chord = chord(.string(spelled)),
            let binding = row(on: chord, layer: layer, snapshot, ask.page)
        else { return refuse("no shortcut on \(spelled)") }
        let row = KeyRow(layer: layer, binding: binding)
        let isOwn = table.held(by: ask.page).contains {
            $0.row.id == row.id && $0.isOwn
        }
        guard !isOwn || !table.isFurther(row, for: ask.page) else {
            return refuse(
                "\(chord) is a second shortcut for an action the shared "
                    + "ones have; only \(ask.page) can have it"
            )
        }
        // No pick takes a key sequence's chord or gives it up (#3124),
        // and one shared takes the chord from the shared row on it, for
        // every profile that follows that.
        func clashes(_ other: KeyRow) -> Bool {
            other.sharesChord(with: row) && other.key != row.key
                && KeyRowTable.clashes(other, row)
        }
        if ask.reach.isShared, table.shared.contains(where: clashes) {
            return refuse(
                "the shared shortcuts use \(chord) for something else, and "
                    + "one of the two is a key sequence; remove it there "
                    + "first"
            )
        }
        let clash = ask.names.sorted().first { name in
            table.rows(for: name).contains(where: clashes)
        }
        if let clash {
            return refuse(
                "\(clash) uses \(chord) for something else, and one of "
                    + "the two is a key sequence; remove it there first"
            )
        }
        let layers = snapshot.storedKeyLayers(for: ask.page)
        snapshot.encodeKeys(
            KeyPageDraft(
                profile: ask.page,
                isLoaded: true,
                layers: layers,
                opened: layers,
                picks: [row.id: ask.reach],
                renames: .none
            )
        )
        return .success(snapshot.keyLayers.standing(row, editing: ask.page))
    }

    /// A layer's checklist is who has the layer: a profile left off the
    /// list loses it, with its shortcuts (#2022).
    static func pickLayer(
        _ name: String,
        _ ask: ReachAsk,
        _ snapshot: inout RuleReachSnapshot
    ) -> Result<ReachStanding, ShortcutRefusal> {
        guard name != KeyLayer.defaultName else {
            return .failure(
                ShortcutRefusal(reason: "every profile has the default layer")
            )
        }
        let page = snapshot.storedKeyLayers(for: ask.page)
        guard let content = page.first(where: { $0.name == name }) else {
            return .failure(ShortcutRefusal(reason: "unknown layer: \(name)"))
        }
        let table = snapshot.layerTable
        var members = ask.names.union([ask.page])
        if ask.reach.isShared {
            members.formUnion(
                table.profiles.filter {
                    table.resolved(name, for: $0) != nil
                }
            )
        }
        do {
            try snapshot.setLayerMembers(
                content,
                shared: ask.reach.isShared,
                profiles: members,
                order: page.map(\.name)
            )
        } catch {
            return .failure(
                ShortcutRefusal(reason: "reach not saved: \(error)")
            )
        }
        return .success(
            ReachStanding(
                isShared: snapshot.layerTable.base[name] != nil,
                users: table.profiles.filter(members.contains),
                differing: []
            )
        )
    }
}
