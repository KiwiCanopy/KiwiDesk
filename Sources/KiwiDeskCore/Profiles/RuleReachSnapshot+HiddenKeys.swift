import Foundation

/// A profile's page less the second chords its rows cannot draw
/// (#4302).
public struct HiddenKeyDrop: Equatable, Sendable {
    public var layers: [KeyLayer]
    public var dropped: [NavigationChords.Dropped] = []
    /// The shared rows that went, by the page's id, a Space verb
    /// keeping its own digit: this profile leaves them out.
    public var leftOut: [UUID] = []
    /// The rows this draft keyed for an action that has a key, by the
    /// page's id (#4437): gone when new, without a key when the files
    /// have them.
    public var refused: [UUID] = []
}

extension RuleReachSnapshot {
    /// `page` with one chord per navigation action. A key this draft
    /// put on a second row loses to one the files have, in every
    /// profile (#4437); `filed` is the page with its Lua filed under
    /// the actions. With `ownRows`, also where the profile holds an own
    /// row beside the shared one: both work and a row draws one
    /// (#1797). Two shared rows the files key are not this profile's to
    /// settle, and a shared chord the draft moved waits for the next
    /// Save.
    public func droppingHiddenKeys(
        _ page: KeyPageDraft,
        filed: [KeyLayer],
        ownRows: Bool,
        liveSpaces: Set<SpaceID>
    ) -> HiddenKeyDrop {
        let first = refusingNewKeys(
            page,
            filed: filed,
            liveSpaces: liveSpaces
        )
        guard ownRows else { return first }
        var page = page
        page.layers = first.layers
        var result = droppingOwnKeys(page, liveSpaces: liveSpaces)
        result.dropped = first.dropped + result.dropped
        result.refused = first.refused
        return result
    }

    private func refusingNewKeys(
        _ page: KeyPageDraft,
        filed: [KeyLayer],
        liveSpaces: Set<SpaceID>
    ) -> HiddenKeyDrop {
        // Whether the files have the row, by its page id: keyed or not.
        var isKeyed: [UUID: Bool] = [:]
        for linked in keyPageLink(page).rows {
            guard let stored = linked.ref.flatMap(keyLayers.row) else {
                continue
            }
            isKeyed[linked.row.id] = !stored.binding.combo.isEmpty
        }
        var result = HiddenKeyDrop(layers: page.layers)
        for layer in filed {
            let rows = layer.pressBindings.filter { !$0.combo.isEmpty }
            let held = rows.filter { isKeyed[$0.id] == true }
            let fresh = rows.filter { isKeyed[$0.id] != true }
            var left: [KeyBinding] = []
            var pairs: [NavigationChords.Dropped] = []
            for row in fresh {
                let holder = held.first {
                    NavigationChords.drawOneRow($0, row, liveSpaces)
                }
                if let holder {
                    pairs.append(.init(dropped: row, kept: holder))
                } else {
                    left.append(row)
                }
            }
            pairs +=
                NavigationChords.deduplicated(
                    left,
                    liveSpaces: liveSpaces
                ).dropped
            result.dropped += pairs
            result.refused += pairs.map(\.dropped.id)
        }
        let refused = Set(result.refused)
        for at in result.layers.indices {
            result.layers[at].bindings =
                result.layers[at].bindings.compactMap { row in
                    guard refused.contains(row.id) else { return row }
                    guard isKeyed[row.id] != nil else { return nil }
                    var row = row
                    row.combo = ""
                    return row
                }
        }
        return result
    }

    private func droppingOwnKeys(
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
