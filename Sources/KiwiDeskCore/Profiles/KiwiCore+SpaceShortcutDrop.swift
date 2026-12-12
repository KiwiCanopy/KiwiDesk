import Foundation

/// Fired when a gone Space's shortcuts left the base and the
/// profiles (#1827) — a write of every shortcut file, not of the
/// live profile, so an open draft of ANY target takes it
/// (`KiwiCore.onShortcutsDropped`).
public typealias ShortcutsDropped = @MainActor (Set<SpaceID>) -> Void
/// Fired when a top-up appended rows to the base layer
/// (`KiwiCore.appendBaseShortcuts`), so an open draft takes them.
public typealias ShortcutsAdded = @MainActor ([KeyBinding]) -> Void

/// A temporary Space's shortcuts go when it drops, and a held
/// Space's when its hold ends (#1827, amending #92 and #1507's "the
/// chord outlives the Space"): its number was made for it and is
/// minted again later, so a leftover chord would aim at an
/// unrelated Space. The ruling is in `docs/design-decisions.md`.
///
/// The end is recorded where it happens — the one Space drop,
/// `forwardWindows(of:to:)`, and the held go-home arms that clear
/// the hold first — and paid at the next retile, the number staying
/// taken until then (`mintedSpaceNumber`, the hold's renumbers).
extension KiwiCore {
    /// Owes `space`'s shortcuts if it is temporary or held as it
    /// ends; a Space an arrangement declares is never either.
    func oweShortcutDropIfLiveOnly(_ space: SpaceID) {
        guard state.heldSpaces[space] != nil || isTemporary(space)
        else { return }
        oweShortcutDrop(space)
    }

    /// Owes `space`'s shortcuts: its temporary life or hold ended.
    /// Only a Space a stored shortcut or gesture names owes one —
    /// the base or any profile's override, the set the drop
    /// rewrites — so an emptied Space with none frees its number at
    /// once (#1790, #3870).
    func oweShortcutDrop(_ space: SpaceID) {
        let all = profiles.allProfiles()
        let base = guiConfigStore.load() ?? guiConfigSeed()
        let overrides = all.compactMap(\.layers).flatMap(\.layers)
        let layers = base.layers + overrides
        let gestures = [base.gesture] + all.compactMap(\.gesture)
        let named =
            layers.contains { layer in
                layer.bindings.contains { $0.names([space]) }
            } || gestures.contains { $0.names([space]) }
        guard named else { return }
        state.owedShortcutDrops.insert(space)
    }

    /// Pays every owed drop once no apply is in flight — at the
    /// retile, and at `stop()` ahead of its capture: each Space
    /// takes every binding naming it — the base and every profile's
    /// override — unless an arrangement declares it, whose binding
    /// is #92's to keep, or the Space is live again (a hold took
    /// the number in the same apply), whose chords are its own. A
    /// failed write keeps the debt, and the number stays taken.
    func payOwedShortcutDrops() {
        // A synced change in flight keeps the debt (#2324): the
        // drop rewrites files the other Mac shares.
        guard profiles.arrangementInFlight == 0, sync.adopting == 0,
            !state.owedShortcutDrops.isEmpty
        else { return }
        let owed = state.owedShortcutDrops
        state.owedShortcutDrops = []
        let declared = profiles.allProfiles().reduce(
            into: Set<SpaceID>()
        ) { $0.formUnion($1.declaredSpaces) }
        let orphaned = owed.filter {
            !declared.contains($0) && !isDeclared($0)
                && state.workspaces[$0] == nil
        }
        guard !orphaned.isEmpty, !dropShortcuts(naming: orphaned) else {
            return
        }
        state.owedShortcutDrops.formUnion(orphaned)
    }

    /// Rewrites `gui.json`'s layers and gestures and every profile
    /// override without a row or gesture run naming `spaces`
    /// (#3870), re-registers the shortcuts and gestures
    /// and tells an open Settings draft through
    /// `onShortcutsDropped`. A Lua-owned config is `init.lua`'s,
    /// which nothing rewrites. False only where a write failed.
    @discardableResult
    func dropShortcuts(naming spaces: Set<SpaceID>) -> Bool {
        guard isGuiManaged, var sidecar = guiConfigStore.load() else {
            return true
        }
        let base = sidecar.layers.removingRows(naming: spaces)
        let baseGesture = sidecar.gesture.removingRuns(
            naming: spaces,
            over: sidecar.shortcutBase
        )
        let baseChanged =
            !base.removed.isEmpty || baseGesture != sidecar.gesture
        let baseNames = Set(sidecar.layers.map(\.name))
        var pending: [Profile] = []
        for var profile in profiles.allProfiles() {
            let before = profile
            profile.layers = profile.layers?.removingRows(
                naming: spaces,
                baseRemoved: base.removed,
                baseLayers: baseNames
            )
            if let gesture = profile.gesture?.removingRuns(
                naming: spaces,
                overBase: baseGesture,
                droppedFrom: sidecar.gesture,
                shortcutBase: sidecar.shortcutBase
            ) {
                profile.gesture = gesture.isEmpty ? nil : gesture
            }
            guard profile != before else { continue }
            pending.append(profile)
        }
        guard baseChanged || !pending.isEmpty else { return true }
        let names = spaces.map(\.raw).sorted().joined(separator: ", ")
        do {
            for profile in pending { try profiles.write(profile) }
            if baseChanged {
                sidecar.layers = base.layers
                sidecar.gesture = baseGesture
                try guiConfigStore.save(sidecar)
            }
        } catch {
            onLog("space \(names) gone: shortcuts not removed: \(error)")
            return false
        }
        onLog("space \(names) gone: its shortcuts removed")
        refreshConfigIssues()
        refreshStructuredOverrides(keys: true)
        onShortcutsDropped(spaces)
        return true
    }
}
