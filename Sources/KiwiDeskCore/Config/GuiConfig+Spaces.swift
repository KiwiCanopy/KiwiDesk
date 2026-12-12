import Foundation

/// Space-level edits and reads of the draft.
extension GuiConfig {
    /// This draft's mode for every space in `spaces`, dense.
    ///
    /// The sparse encoding omits `.bsp`, and a reader that
    /// spells that default itself is a second copy of it — which
    /// is how a mode-scoped write can disagree with the apply
    /// beside it (#1179).
    public func modes(
        for spaces: [SpaceID]
    ) -> [SpaceID: LayoutMode] {
        var dense: [SpaceID: LayoutMode] = [:]
        for space in spaces {
            dense[space] = spaceModes[space] ?? .bsp
        }
        return dense
    }

    /// Renames a space across all references, overrides, keybindings
    /// and gestures (#13, #3855).
    @discardableResult
    public mutating func renameSpace(
        from: SpaceID,
        to: SpaceID
    ) -> Bool {
        guard from != to else { return true }
        guard !to.raw.isEmpty else { return false }
        guard spaces.contains(from), !spaces.contains(to) else {
            return false
        }
        spaces = spaces.map { $0 == from ? to : $0 }
        if let mode = spaceModes.removeValue(forKey: from) {
            spaceModes[to] = mode
        }
        if let pin = spacePins.removeValue(forKey: from) {
            spacePins[to] = pin
        }
        lineups.renameSpace(from: from, to: to)
        if fallbackSpace == from { fallbackSpace = to }
        settings.renameSpace(from: from, to: to)
        for (app, space) in appRules where space == from {
            appRules[app] = to
        }
        for (rule, space) in titledAppRules where space == from {
            titledAppRules[rule] = to
        }
        // A sequence's end keys are renamed too (#1871).
        layers = layers.map { layer in
            layer.mappingActions { binding in
                var binding = binding
                binding.lua = SpaceLuaArg.rename(
                    in: binding.lua,
                    from: from.raw,
                    to: to.raw
                )
                return binding
            }
        }
        // The gestures follow as the shortcuts do (#3855).
        gesture = gesture.mapLayers { _, map in
            map.mappingRuns { action in
                var action = action
                action.lua = SpaceLuaArg.rename(
                    in: action.lua,
                    from: from.raw,
                    to: to.raw
                )
                return action
            }
        }
        // Rows a deleted `to` left behind (#92) now meet the
        // renamed ones; nothing else is touched.
        NavigationChords.deduplicate(&self, touching: to)
        return true
    }

    /// Deletes a space and all profile-scoped overrides (#68) — a
    /// pin left behind keeps the space in `Profile.declaredSpaces`
    /// and the next authoritative load resurrects it. Deliberately
    /// does NOT touch `appRules` (unlike `renameSpace`): app rules
    /// are global, and another profile may still declare a space
    /// of this name. `titledAppRules` likewise.
    public mutating func removeSpace(_ space: SpaceID) {
        spaces.removeAll { $0 == space }
        spaceModes[space] = nil
        spacePins[space] = nil
        lineups.removeSpace(space)
        if fallbackSpace == space { fallbackSpace = nil }
        settings.removeSpace(space)
    }

    /// Puts `space` back as `other` holds it — its place in the
    /// list, its mode, pin, fallback and per-space
    /// settings — the inverse of `removeSpace` (#792).
    public mutating func restoreSpace(
        _ space: SpaceID,
        from other: GuiConfig
    ) {
        if !spaces.contains(space),
            let at = other.spaces.firstIndex(of: space)
        {
            spaces.insert(space, at: min(at, spaces.count))
        }
        spaceModes[space] = other.spaceModes[space]
        spacePins[space] = other.spacePins[space]
        for index in lineups.indices {
            guard let from = other.lineups.named(lineups[index].name)
            else { continue }
            lineups[index].restoreSpace(space, from: from)
        }
        if other.fallbackSpace == space { fallbackSpace = space }
        settings.restoreSpace(space, from: other.settings)
    }

    /// True if deleting space would drop custom overrides (#205).
    /// The settings half probes by mutating a copy and comparing,
    /// so it can never drift from `TilingSettings.removeSpace`'s
    /// reflection-guarded map list.
    public func carriesOverrides(_ space: SpaceID) -> Bool {
        if spacePins[space] != nil { return true }
        if fallbackSpace == space { return true }
        var probe = settings
        probe.removeSpace(space)
        return probe != settings
    }
}
