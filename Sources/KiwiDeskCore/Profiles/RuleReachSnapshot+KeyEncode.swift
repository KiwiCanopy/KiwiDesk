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
            KeyLayerOverride.diff(base: base, edited: draft.layers),
            for: name
        )
        keyPage = KeyPage(
            profile: name,
            layers: draft.layers,
            isLoaded: draft.isLoaded
        )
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
    /// The base layers the save leaves.
    public var keyBase: [KeyLayer] { pageKeyBase ?? storedKeyBase }

    /// Whether the shared shortcuts are no longer the file's.
    var keyBaseMoved: Bool {
        !RuleReachTable<String>.sameShortcuts(keyBase, fileKeyBase)
    }

    /// `name`'s shortcut override as the save writes it.
    func keyOverride(for name: String) -> KeyLayerOverride? {
        if let page = loadedPage, page.profile == name {
            return KeyLayerOverride.diff(base: keyBase, edited: page.layers)
        }
        return keyPage == nil
            ? storedKeyOverrides[name] : encodedKeyOverrides[name]
    }

    /// Whether `name`'s shortcut override must be written: its file
    /// would answer over the new shared rows otherwise than the draft
    /// says. That catches an edit that reached it, a copy of a shared
    /// row its file still holds (#4299), and a left-out mark a row of
    /// another action has moved under.
    public func keyOverrideMoved(_ name: String) -> Bool {
        // A row can turn shared, or its own, and answer the same.
        if keyOverrideRelaid(name) || keyRowsMoved.contains(name) {
            return true
        }
        let base = keyBase
        let file = fileKeyCopies[name] ?? fileKeyOverrides[name]
        if let file, hasLostMark(file, over: base) { return true }
        let now = keyOverride(for: name)?.resolved(onto: base) ?? base
        let left = file?.resolved(onto: base) ?? base
        return !left.elementsEqual(now, by: Self.sameAnyOrder)
    }

    /// Whether `file` leaves out a shared row that is gone, so the mark
    /// would wait for the next one on its chord.
    private func hasLostMark(
        _ file: KeyLayerOverride,
        over base: [KeyLayer]
    ) -> Bool {
        func holds(_ layers: [KeyLayer], _ name: String, _ chord: String)
            -> Bool
        {
            layers.contains {
                $0.name == name
                    && $0.bindings.contains { $0.combo == chord }
            }
        }
        return file.removed.contains { name, chords in
            chords.contains {
                holds(fileKeyBase, name, $0) && !holds(base, name, $0)
            }
        }
    }
}
