import Foundation

/// A change from outside laid over a page with unsaved renames (#4477):
/// the files still have the old names. What it writes is matched under
/// theirs, gets the page's and is recorded, so the way back finds it.
extension RenameRecord {
    /// `layers`, a page's own, under the names the files have.
    public func inFileNames(_ layers: [KeyLayer]) -> [KeyLayer] {
        layers.map { $0.mappingRows(unrenamed) }
    }

    /// `layers`, once a change was laid over `inFileNames(page)`, under
    /// the page's names again. A row the change left alone has the text
    /// it had.
    public mutating func inPageNames(
        _ layers: [KeyLayer],
        of page: [KeyLayer]
    ) -> [KeyLayer] {
        let had = Self.texts(page)
        return layers.map { layer in
            layer.mappingRows { row in
                row.mappingEndKeys { end in
                    let place = Place(end)
                    if let own = had[place],
                        unrenamed(own, at: place) == end.lua
                    {
                        return end.running(own)
                    }
                    return taken(end)
                } ?? row
            }
        }
    }

    /// `row`, new from the files, as the page has it.
    public mutating func take(_ row: KeyBinding) -> KeyBinding {
        row.mappingEndKeys { taken($0) } ?? row
    }

    /// `layer`, new from the files, as `page`, which has no layer of its
    /// name, gets it. A row that only the renames give another row's
    /// action stays off the page, recorded as one a rename took off it:
    /// the one the renames take off `files`, the saved page, so the page
    /// keeps the key it would have had (#4582).
    public mutating func take(
        _ layer: KeyLayer,
        onto page: GuiConfig,
        from files: GuiConfig
    ) -> KeyLayer {
        var files = files
        files.layers = [layer]
        let kept = Set(
            files.replaying(keyHalf.pageNames).layers.flatMap(\.bindings)
                .map(\.id)
        )
        let replaced = layer.bindings.map(\.id).filter { !kept.contains($0) }
        var layer = layer.mappingRows { take($0) }
        let second =
            replaced
            + NavigationChords.deduplicated(
                layer.bindings.filter { kept.contains($0.id) },
                liveSpaces: Set(page.spaces)
            ).dropped.filter {
                !$0.dropped.combo.isEmpty && !$0.kept.combo.isEmpty
                    && !NavigationChords.sameAction(
                        unrenamed($0.dropped),
                        unrenamed($0.kept)
                    )
            }.map(\.dropped.id)
        guard !second.isEmpty else { return layer }
        var before = page
        before.layers.append(layer)
        layer.bindings.removeAll { second.contains($0.id) }
        var after = page
        after.layers.append(layer)
        prune(to: before)
        _ = drop(PageRenames(), from: before, to: after)
        return layer
    }

    private mutating func taken(_ end: KeyBinding) -> KeyBinding {
        let lua = keyHalf.pageNames.renamed(end.lua)
        keyHalf.texts[Place(end)] = Text(was: end.lua, now: lua)
        return end.running(lua)
    }

    /// The Space the files give the rule at `place`, as the page has it;
    /// nil for a rule they lost.
    public mutating func take(_ space: SpaceID?, at place: Place) -> SpaceID? {
        guard let space else {
            ruleHalf.texts[place] = nil
            return nil
        }
        let now = ruleHalf.pageNames.spaces[space] ?? space
        ruleHalf.texts[place] = Text(was: space.raw, now: now.raw)
        return now
    }

    /// What the files have for the gesture `key`, every arm of a split
    /// as the page has it; nil for one they lost.
    public mutating func take(
        _ entry: GestureEntry?,
        at key: LayerGestureKey
    ) -> GestureEntry? {
        let spelling = key.spelling
        ruleHalf.texts = ruleHalf.texts.filter {
            $0.key.family != .gesture || $0.key.key != spelling
        }
        guard case .bound(let action)? = entry else { return entry }
        let names = ruleHalf.pageNames
        let taken = action.mappingArms { arm, lua in
            let now = names.renamed(lua)
            let place = Place(.gesture, spelling, arm: arm)
            ruleHalf.texts[place] = Text(was: lua, now: now)
            return now
        }
        return .bound(taken)
    }
}

extension KeyLayer {
    fileprivate func mappingRows(
        _ change: (KeyBinding) -> KeyBinding
    ) -> KeyLayer {
        var layer = self
        layer.bindings = bindings.map(change)
        return layer
    }
}
