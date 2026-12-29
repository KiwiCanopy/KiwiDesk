import Foundation

/// A profile's page less the second chords its rows cannot draw
/// (#4302).
public struct HiddenKeyDrop: Equatable, Sendable {
    public var layers: [KeyLayer]
    public var dropped: [NavigationChords.Dropped] = []
    /// The shared rows that went, by the page's id, a Space verb
    /// keeping its own digit: this profile leaves them out.
    public var leftOut: [UUID] = []
}

extension RuleReachSnapshot {
    /// `page` with one chord per navigation action where the profile
    /// holds an own row beside the shared one: both work and a row
    /// draws one (#1797). Two shared rows are not this profile's to
    /// settle, and a shared chord the draft moved waits for the next
    /// Save.
    public func droppingHiddenKeys(
        _ page: KeyPageDraft,
        liveSpaces: Set<SpaceID>
    ) -> HiddenKeyDrop {
        var shared: Set<UUID> = []
        // A shared row the page moved is on no shared chord yet.
        var unmoved: Set<UUID> = []
        for linked in keyPageLink(page).rows {
            guard let id = linked.sharedID,
                let stored = keyLayers.row(.shared(id))
            else { continue }
            shared.insert(linked.row.id)
            if stored.runsAs(linked.row) { unmoved.insert(linked.row.id) }
        }
        var result = HiddenKeyDrop(layers: page.layers)
        for at in page.layers.indices {
            let rows = page.layers[at].pressBindings.filter {
                !$0.combo.isEmpty
            }
            let pairs = NavigationChords.deduplicated(
                rows.filter { shared.contains($0.id) }
                    + rows.filter { !shared.contains($0.id) },
                liveSpaces: liveSpaces
            ).dropped
            for pair in pairs {
                if shared.contains(pair.dropped.id) {
                    guard !shared.contains(pair.kept.id),
                        unmoved.contains(pair.dropped.id)
                    else { continue }
                    result.leftOut.append(pair.dropped.id)
                }
                result.layers[at].bindings.removeAll {
                    $0.id == pair.dropped.id
                }
                result.dropped.append(pair)
            }
        }
        return result
    }
}
