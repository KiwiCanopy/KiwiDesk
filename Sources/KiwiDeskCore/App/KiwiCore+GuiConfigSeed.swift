import AppKit
import Foundation

/// The "seed / overlay a `GuiConfig` from live or stored-profile
/// state" helpers behind `loadGuiConfig()` / `loadGuiConfig(
/// editing:)` — split out of `KiwiCore+GuiConfig.swift` to stay
/// under the file-size ceiling.
extension KiwiCore {
    /// Copies a *stored* profile's tiling into the model —
    /// sibling of `overlayLiveProfileState`, reading the profile
    /// instead of live state. Pins come from the set covering the
    /// connected monitors (empty when none matches, i.e. the
    /// Canvas can't be edited for this profile right now).
    func overlayProfileState(
        _ config: inout GuiConfig,
        from profile: Profile
    ) {
        config.settings = resolvedSettings(of: profile)
        config.spaceModes = profile.spaceModes
        config.lineups = profile.lineups ?? []
        config.spacePins =
            profile.set(matching: liveFingerprints) == nil
            ? [:]
            : arrangement(of: profile, in: screenOrder(for: profile))
        // The space set is the profile's own — NOT unioned with
        // the live sidecar's spaces, or editing a profile for
        // other hardware would graft this machine's spaces into
        // it on save (mirrors `applyProfileScopedState`, #18).
        // Stored order is authoritative (#75); `orderedSpaces`
        // appends any declared space absent from the list.
        config.spaces = profile.orderedSpaces
        config.fallbackSpace = profile.fallbackSpace
        // Shortcuts tab in override mode (#55 phase 7): the
        // tabs edit the RESOLVED modes (base + this profile's
        // sparse override); `overwriteProfile` diffs them back
        // against the base on save.
        config.layers = ConfigResolver.resolvedLayers(
            base: config.layers,
            profile: profile.layers
        )
        // App Rules tab in override mode (#109): same
        // resolve-edit-diff cycle over the flat rule map.
        config.appRules = ConfigResolver.resolvedAppRules(
            base: config.appRules,
            profile: profile.appRules
        )
        config.titledAppRules = ConfigResolver.resolvedTitledAppRules(
            base: config.titledAppRules,
            profile: profile.titledAppRules
        )
        config.floatRules =
            profile.floatRules?.resolved(
                onto: config.floatRules,
                normalizing: AppTitleRule.normalizedRule
            ) ?? config.floatRules
        config.ignoreRules =
            profile.ignoreRules?.resolved(
                onto: config.ignoreRules,
                normalizing: IgnoreRules.normalizedRule
            ) ?? config.ignoreRules
        config.scrollGesture =
            profile.scrollGesture?.resolved(onto: config.scrollGesture)
            ?? config.scrollGesture
        config.gesture = config.gesture.overlaid(by: profile.gesture)
        config.spaceHistory = profile.spaceHistory ?? config.spaceHistory
        config.modeCycle = profile.modeCycle ?? config.modeCycle
        config.focusWrap = profile.focusWrap ?? config.focusWrap
        config.tileRules =
            profile.tileRules?.resolved(
                onto: config.tileRules,
                normalizing: FloatGuess.normalizedRule
            ) ?? config.tileRules
        config.floatAutomatically =
            profile.floatAutomatically ?? config.floatAutomatically
    }

    /// Copies the live profile-scoped state into the model:
    /// tiling settings and monitor pins from live, and the per-space
    /// MODES from the saved profile.
    ///
    /// The modes are the one field that does NOT come from live
    /// (#1179): the draft narrates the PROFILE, the quick menu
    /// narrates the session. Everything else mirrors live
    /// deliberately — which spaces exist and their ORDER are
    /// live's to state (#75/#55, below), and pins and the Main
    /// role travel with them.
    func overlayLiveProfileState(
        _ config: inout GuiConfig
    ) {
        config.settings = tiler.settings
        var modes: [SpaceID: LayoutMode] = [:]
        var live: [SpaceID] = []
        // SPARSE, so a live space the profile never carried
        // keeps its live mode rather than being read as `.bsp`
        // and then written as one (code review, 2026-08-31).
        let saved = savedProfileModes()
        for space in capturedSpaces {
            live.append(space.id)
            let mode = saved?[space.id] ?? space.mode
            if mode != .bsp {
                modes[space.id] = mode
            }
        }
        config.spaceModes = modes
        // Live state is authoritative for which spaces EXIST
        // and for their ORDER (#75/#55): every profile apply
        // and every GUI save reconciles the live order via
        // `WorkspaceManager.reorder`, so the live list already
        // carries the chosen display order — while the
        // sidecar's list can be stale (e.g. right after
        // loading a profile whose order differs). A bare space
        // only in `gui.json` is seeded into live at boot
        // (`seedGuiSpaces`, #77), so it is present here too.
        config.spaces = SpaceID.deduplicated(live)
        config.spacePins = storedPins(over: config.spacePins)
        config.fallbackSpace = fallbackSpace
        // The profile's, never a session declaration (#3821 r. 15).
        config.lineups = lineups.stored
    }

    /// Save-time freshness net for the dashboard: appends
    /// spaces that appeared live *after* the model was seeded
    /// (a profile load or a hotkey-created space while the
    /// dashboard sat open). Without it, `applyProfileScopedState`
    /// read those spaces as deleted-in-the-Spaces-tab and pruned
    /// them — snapping focus to the first space on every save.
    /// Staged edits stay authoritative: a space present in
    /// `seed` but removed from the model was deleted by the
    /// user this session and is not resurrected.
    public func mergeLiveSpaces(
        into config: inout GuiConfig,
        seededWith seed: [SpaceID]
    ) {
        var known = Set(seed)
        known.formUnion(config.spaces)
        for space in capturedSpaces
        where !known.contains(space.id) {
            config.spaces.append(space.id)
            if space.mode != .bsp {
                config.spaceModes[space.id] = space.mode
            }
        }
    }

    /// The starter space set a fresh install gets — chosen for the
    /// connected screens' shapes (#678 Phase 4 pass 11, turn 15b;
    /// superseding the five-per-display ladder of #466 and the
    /// flat nine of #270). One generator behind both first-run
    /// pads (empty list and the single-space signature) so the
    /// count can't drift between them; the per-space MODES and
    /// pins are applied and persisted separately by
    /// `seedFirstRunStarterProfile()`, since `gui.json` carries
    /// only the space list and shortcuts.
    func starterSpaces() -> [SpaceID] {
        StarterSetup.spaces(sizes: starterSizes())
    }

    /// The connected screens' sizes in positional order — the one
    /// accessor behind the `gui.json` space list, the Starter
    /// profile and Glass (#1739), so none sizes to other screens.
    func starterSizes() -> [CGSize] {
        StarterSetup.sizes(
            displays: starterDisplays(),
            mainID: PositionalDisplays.liveMainID
        )
    }

    /// Connected displays the starter is sized for
    /// (`connectedDisplays()`). Read through `starterSizes`, so the
    /// space count, the Starter profile and Glass can't size to
    /// different displays.
    func starterDisplays() -> [Display] {
        connectedDisplays()
    }

    /// The connected displays: the published ones, else — before
    /// the event loop's first `publishDisplays`, as `loadConfig`
    /// and a booting `init.lua` run — the same `NSScreen` source
    /// `publishDisplays` reads. Live state wins when present
    /// (tests seed displays there to drive this deterministically).
    func connectedDisplays() -> [Display] {
        let live = state.workspaces.allDisplays
        if !live.isEmpty { return live }
        return ScreenList.all.compactMap { $0.kiwiDisplay }
    }

    /// `starterDisplays().count`, floored at one — a Mac always
    /// drives at least one screen even if the read comes back
    /// empty (headless CI).
    func starterDisplayCount() -> Int {
        max(1, starterDisplays().count)
    }

    /// Builds an editable model from the running configuration.
    /// Keybindings and mode icons are recovered from the source
    /// file via `recoverKeybindings` (#4); the sidecar owns them
    /// once saved.
    func guiConfigSeed() -> GuiConfig {
        var config = GuiConfig()
        config.settings = tiler.settings
        config.appRules = globalRuleBase.appRules
        config.titledAppRules = globalRuleBase.titledAppRules
        config.spacePins = storedPins(over: config.spacePins)
        config.fallbackSpace = fallbackSpace
        config.lineups = lineups.stored
        config.layers = recoverKeybindings()
        config.floatRules = globalRuleBase.floatRules
        config.ignoreRules = globalRuleBase.ignoreRules
        config.tileRules = globalRuleBase.tileRules
        config.floatAutomatically = globalRuleBase.floatAutomatically
        // The base `init.lua`'s verbs declared (#1656).
        config.scrollGesture = mouse.scroll.base
        // The bindings `init.lua`'s `gesture.bind` wrote (#3199).
        config.gesture = mouse.gestures.base
        config.spaceHistory = spaceHistory.base
        config.modeCycle = modeCycle.base
        config.focusWrap = focusWrap.base
        var modes: [SpaceID: LayoutMode] = [:]
        var defined: [SpaceID] = []
        for space in capturedSpaces {
            defined.append(space.id)
            if space.mode != .bsp { modes[space.id] = space.mode }
        }
        config.spaceModes = modes
        // De-dup only — live order is authoritative (#75).
        config.spaces = SpaceID.deduplicated(
            defined + Array(modes.keys)
        )
        if config.spaces.isEmpty {
            config.spaces = starterSpaces()
        }
        config.profileBindings = desktopBindings
        seedDefaultShortcuts(&config)
        return config
    }

    /// First-run starter shortcuts (#91): when no mode carries
    /// a single binding — a fresh install, or an `init.lua`
    /// that declares none — the base `default` mode gets the
    /// starter set so a new user can drive KiwiDesk immediately.
    /// Also pads `config.spaces` on the bare first-run signature
    /// (see below) — a deliberate second effect, kept here rather
    /// than in `guiConfigSeed` because it depends on this same
    /// no-binding guard. Never fires once a user (or Lua) authored
    /// any binding, in any mode — idempotent by that guard, so the
    /// space padding is a first-run-only effect and never pollutes
    /// a Lua-managed user's space list.
    private func seedDefaultShortcuts(
        _ config: inout GuiConfig
    ) {
        guard
            config.layers.allSatisfy({ $0.bindings.isEmpty }),
            let index = config.layers.firstIndex(
                where: { $0.isDefault }
            )
        else { return }
        // First run reports only the ACTIVE Space (#270): the live
        // list is a single numbered space (usually ["1"]), which
        // would seed only ⌃⌥1. Pad just that bare signature to the
        // per-display set the empty state already uses, so the
        // scaled digit shortcuts (⌃⌥1–5 on one display, …+0 on two)
        // all work out of the box (#466). A named or multi-space
        // list is a configured setup — left exactly as discovered
        // so the seed never invents spaces the user didn't (dedup
        // keeps the live space first, #75).
        if config.spaces.count == 1,
            Int(config.spaces[0].raw) != nil
        {
            config.spaces = SpaceID.deduplicated(
                config.spaces + starterSpaces()
            )
        }
        config.layers[index].bindings =
            DefaultKeybindings.bindings(
                spaces: config.spaces,
                resizeStep: Int(config.settings.resizeStep),
                base: config.shortcutBase,
                undoKey: layoutUndoKey
            )
    }

    /// The key the undo pair seeds on, by letter on the active
    /// layout (#3599), the `undoKey:` every default-row producer
    /// takes (`UndoKeySeedCensusTests`).
    public var layoutUndoKey: String {
        DefaultKeybindings.layoutUndoKey(keyCodeTyping: keyCodeTyping)
    }
}
