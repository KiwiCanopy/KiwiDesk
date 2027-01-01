import Foundation

/// The one door an edited page of shortcuts enters the files by
/// (#4312): the Settings draft and the `shortcut.*` verbs alike.
extension RuleReachSnapshot {
    /// The rows `page`'s shape stands for in the files.
    func keyPageLink(_ page: KeyPageDraft) -> KeyPageLink {
        KeyPageLink(
            page,
            files: fileKeyOverrides[page.profile]?.resolved(onto: fileKeyBase)
                ?? fileKeyBase,
            table: keyLayers
        )
    }

    /// The rows that left `page` since it was opened, by the id it had
    /// for each, whether each stood for a shared one, and the rows it
    /// gained.
    public func keyPageChange(_ page: KeyPageDraft)
        -> (gone: [UUID: (row: KeyRow, isShared: Bool)], added: [KeyRow])
    {
        let link = keyPageLink(page)
        var gone: [UUID: (row: KeyRow, isShared: Bool)] = [:]
        for left in link.gone {
            if let id = left.openedID {
                gone[id] = (left.row, left.sharedID != nil)
            }
        }
        return (gone, link.rows.filter { $0.ref == nil }.map(\.row))
    }

    /// Writes `draft` into the key table and derives the shared layers
    /// and each reached profile's override from it. After the layer
    /// passes, once.
    public mutating func encodeKeys(_ draft: KeyPageDraft) {
        let name = draft.profile
        let stored = storedKeyLayers(for: name)
        // Through the file's own spelling where it repeats a shared one.
        var draft = draft
        draft.layers = draft.layers.spellingSequences(
            as: fileKeyCopies[name]?.layers ?? []
        ).spellingSequences(as: stored)
        draft = draft.spellingChords(as: keyLayers)
        var holders: [String: Set<String>] = [:]
        for profile in keyLayers.profiles {
            for layer in storedKeyLayers(for: profile) {
                holders[layer.name, default: []].insert(profile)
            }
        }
        var edit = KeyPageEdit(
            draft,
            link: keyPageLink(draft),
            table: keyLayers,
            holders: holders,
            sharedLayers: Set(storedKeyBase.map(\.name))
        )
        edit.run()
        keyRowsMoved = Set(
            keyLayers.profiles.filter {
                $0 != name && !edit.table.holdsSame($0, as: keyLayers)
            }
        )
        keyLayers = edit.table
        keyReach = edit.reach
        let base = keyLayers.baseLayers(
            shells(of: draft, over: stored)
        )
        pageKeyBase = base
        // The page is what its profile runs, whole.
        keyLayers.read(
            KeyLayerOverride.diff(
                base: base,
                edited: draft.layers,
                leaving: edit.table.leftOut(by: name)
            ),
            for: name
        )
        keyPage = KeyPage(
            profile: name,
            layers: draft.layers,
            isLoaded: draft.isLoaded
        )
        encodeOthers(besides: name, over: base)
    }

    /// `encodeKeys` with no profile's page on screen: `layers` become
    /// the shared ones whole, and each profile keeps leaving out the
    /// rows it did, wherever they went. The caller writes `layers` to
    /// gui.json as they are, so they keep their own spelling.
    public mutating func encodeSharedKeys(
        _ layers: [KeyLayer],
        opened: [KeyLayer]
    ) {
        let names = Set(layers.map(\.name))
        let page = KeyPageDraft(
            // No profile has it, so its page is the shared rows.
            profile: "",
            isLoaded: true,
            layers: layers.spellingSequences(as: storedKeyBase),
            opened: opened,
            // No profile's Spaces or lineups are on it.
            renames: .none
        )
        var edit = KeyPageEdit(
            page,
            link: keyPageLink(page),
            table: keyLayers,
            holders: [:],
            sharedLayers: names
        )
        edit.run()
        keyLayers = edit.table
        // A deleted layer's rows go with their marks.
        keyLayers.shared.removeAll { !names.contains($0.layer) }
        let left = Set(keyLayers.shared.map(\.id))
        keyLayers.marks = keyLayers.marks.mapValues {
            $0.intersection(left)
        }
        pageKeyBase = layers
        encodeOthers(besides: "", over: layers)
    }

    private mutating func encodeOthers(
        besides name: String,
        over base: [KeyLayer]
    ) {
        for profile in keyLayers.profiles where profile != name {
            encodedKeyOverrides[profile] = keyLayers.override(
                for: profile,
                original: storedKeyOverrides[profile],
                base: base
            )
        }
    }

    /// The shared layers with an icon the loaded page changed. Which
    /// layers there are is the layer pass's alone (#2022).
    private func shells(of draft: KeyPageDraft, over stored: [KeyLayer])
        -> [KeyLayer]
    {
        guard draft.isLoaded else { return storedKeyBase }
        return storedKeyBase.map { shared in
            guard
                let page = draft.layers.first(where: {
                    $0.name == shared.name
                }),
                let seen = stored.first(where: { $0.name == shared.name }),
                page.icon != seen.icon
            else { return shared }
            return KeyLayer(
                name: shared.name,
                icon: page.icon,
                bindings: shared.bindings
            )
        }
    }
}

extension RuleReachSnapshot {
    /// `name`'s page as the save spells it, for a stored page's own Save
    /// (`overwriteProfile`); nil where another page was encoded.
    public func pageLayers(of name: String) -> [KeyLayer]? {
        keyPage.flatMap { $0.profile == name ? $0.layers : nil }
    }

    /// The base layers the save leaves.
    public var keyBase: [KeyLayer] { pageKeyBase ?? storedKeyBase }

    /// Whether the shared shortcuts are no longer the file's.
    var keyBaseMoved: Bool {
        !RuleReachTable<String>.sameShortcuts(keyBase, fileKeyBase)
    }

    /// `name`'s shortcut override as the save writes it.
    func keyOverride(for name: String) -> KeyLayerOverride? {
        if let page = keyPage, page.profile == name {
            return KeyLayerOverride.diff(
                base: keyBase,
                edited: page.layers,
                leaving: keysLeftOut(by: name)
            )
        }
        return pageKeyBase == nil
            ? storedKeyOverrides[name] : encodedKeyOverrides[name]
    }

    /// Whether `name`'s shortcut override must be written: its file
    /// would answer over the new shared rows otherwise than the draft
    /// says. That catches an edit that reached it, a copy of a shared
    /// row its file still holds (#4299), and a left-out mark whose row
    /// has moved.
    public func keyOverrideMoved(_ name: String) -> Bool {
        // A row can turn shared, or its own, and answer the same.
        if keyOverrideRelaid(name) || keyRowsMoved.contains(name) {
            return true
        }
        let base = keyBase
        let file = fileKeyCopies[name] ?? fileKeyOverrides[name]
        if marksMoved(name) { return true }
        let now = keyOverride(for: name)?.resolved(onto: base) ?? base
        let left = file?.resolved(onto: base) ?? base
        return !left.elementsEqual(now, by: Self.sameAnyOrder)
    }

    /// The shared shortcuts `name` leaves out, by layer, on the chords
    /// the save gives them: its own Save's diff cannot tell one whose
    /// chord another row took.
    public func keysLeftOut(by name: String) -> [String: [String]] {
        keyLayers.leftOut(by: name)
    }

    /// Whether `name`'s file leaves out other chords than the save would:
    /// one whose row is gone or has moved would wait for the next row
    /// there. A mark on a chord no shared row had says nothing.
    func marksMoved(_ name: String) -> Bool {
        func marks(_ removed: [String: [String]]?, over base: [KeyLayer])
            -> Set<[String]>
        {
            let held = Set(
                base.flatMap { layer in
                    layer.bindings.map { [layer.name, $0.combo] }
                }
            )
            return Set(
                (removed ?? [:]).flatMap { layer, chords in
                    chords.map { [layer, $0] }
                }
            ).intersection(held)
        }
        let file = fileKeyCopies[name] ?? fileKeyOverrides[name]
        return marks(file?.removed, over: fileKeyBase)
            != marks(keyOverride(for: name)?.removed, over: keyBase)
    }
}
