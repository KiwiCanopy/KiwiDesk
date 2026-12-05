import Foundation

/// The GUI dashboard's read/write bridge to the running core.
///
/// Reading: the dashboard opens the `gui.json` sidecar when it
/// exists, else seeds an editable model from live state. Any
/// hand-written Lua touching managed vocabulary flips the
/// editor into raw-Lua fallback (`configHasForeignCode`).
///
/// Writing: the model is persisted to the sidecar and the
/// config reloaded — the structured loader applies it directly
/// (#55). `init.lua` is never touched by a save: it is
/// hooks-only, owned by the user.
extension KiwiCore {
    public var guiConfigStore: GuiConfigStore {
        var store = GuiConfigStore(
            directory: configDirectory,
            machine: machineDirectory
        )
        store.migrationBackups = migrationBackups
        // #1230: read here so every write stamps the CURRENT
        // Desktop memory — the accessor runs immediately before
        // the save it feeds, and most callers hand back a config
        // they loaded earlier.
        store.liveDesktopSpaces = persistedDesktopSpaces()
        store.liveDesktopAreaSpaces = persistedDesktopAreaSpaces()
        store.liveAppWide = appWideStamp
        store.liveLook = sharedLook
        return store
    }

    /// The base keybinding modes every profile override
    /// resolves onto AND diffs against — the ONE definition
    /// shared by the resolve side (`loadGuiConfig(editing:)`),
    /// the diff side (`overwriteProfile`, which inlines it to
    /// reuse a single sidecar decode), and the GUI's
    /// override-mode baseline (#55). Sidecar modes when the
    /// sidecar decodes; the live seed otherwise. Asymmetric
    /// bases would mint spurious overrides (e.g. the whole
    /// recovered set diffed against []) and spurious removals
    /// (a base row the page never saw, #1393). The seed branch is
    /// time-dependent (recovers from the live VM) — callers
    /// should read it once per edit/save cycle, not cache it
    /// across reloads.
    public func baseKeyLayers() -> [KeyLayer] {
        (guiConfigStore.load() ?? guiConfigSeed()).layers
    }

    /// The authored gui.json config WITHOUT `loadGuiConfig()`'s
    /// live-profile overlay — the persisted shape as written. The
    /// read-only shortcuts panel reads this while window management
    /// is paused (#326): the live overlay carries an empty space
    /// list when the engine hasn't discovered spaces, which would
    /// misfile space shortcuts. nil when no sidecar exists.
    public func persistedGuiConfig() -> GuiConfig? {
        guiConfigStore.load()
    }

    /// The base app→space rules every profile override
    /// resolves onto AND diffs against — `baseKeyLayers()`'s
    /// app-rule sibling (#109), with the same one-definition
    /// and read-once-per-cycle caveats.
    public func baseAppRules() -> [String: SpaceID] {
        guard isGuiManaged else { return globalRuleBase.appRules }
        guard let rules = guiConfigStore.load()?.appRules else {
            return globalRuleBase.appRules
        }
        return AppRuleOverride.normalized(
            rules,
            normalizing: AppRuleOverride.bareKey
        )
    }

    /// The base titled Space rules, `baseAppRules()`'s titled
    /// sibling (#3341).
    public func baseTitledAppRules() -> [String: SpaceID] {
        guard isGuiManaged,
            let rules = guiConfigStore.load()?.titledAppRules
        else { return globalRuleBase.titledAppRules }
        return AppRuleOverride.normalized(
            rules,
            normalizing: AppTitleRule.normalizedRule
        )
    }

    /// Global float-rule base for the stored-profile editor.
    public func baseFloatRules() -> [String] {
        guard isGuiManaged else { return globalRuleBase.floatRules }
        guard let rules = guiConfigStore.load()?.floatRules else {
            return globalRuleBase.floatRules
        }
        return FloatRules(rules).rawRules
    }

    /// Global ignore-rule base. The GUI has no ignore editor yet,
    /// but stored-profile loads resolve it for preservation parity.
    public func baseIgnoreRules() -> [String] {
        guard isGuiManaged else { return globalRuleBase.ignoreRules }
        guard let rules = guiConfigStore.load()?.ignoreRules else {
            return globalRuleBase.ignoreRules
        }
        return IgnoreRules(rules).rawRules
    }

    /// The editable model for the dashboard: the saved sidecar
    /// if present, otherwise a snapshot of live state. The
    /// sidecar only persists the global fields; the
    /// profile-scoped ones (tiling, modes, pins) are overlaid
    /// from live state, whose source of truth is the active
    /// profile (#36).
    public func loadGuiConfig() -> GuiConfig {
        guard var config = guiConfigStore.load() else {
            return guiConfigSeed()
        }
        overlayLiveProfileState(&config)
        return config
    }

    /// The editable model for **a stored profile**, not the live
    /// one (#18): global fields come from the sidecar/live seed
    /// exactly as `loadGuiConfig()`, but the profile-scoped
    /// fields are overlaid from `name`'s JSON instead of live
    /// state — so the dashboard can edit a saved profile without
    /// switching the running layout. Throws if the profile is
    /// unreadable (the caller falls back to live editing).
    public func loadGuiConfig(
        editing name: String
    ) throws -> GuiConfig {
        let profile = try profiles.read(name: name)
        var config = guiConfigStore.load() ?? guiConfigSeed()
        config.appRules = baseAppRules()
        config.titledAppRules = baseTitledAppRules()
        config.floatRules = baseFloatRules()
        config.ignoreRules = baseIgnoreRules()
        if !isGuiManaged {
            // A stale sidecar is no base for a Lua-owned config.
            config.tileRules = globalRuleBase.tileRules
            config.floatAutomatically = globalRuleBase.floatAutomatically
        }
        overlayProfileState(&config, from: profile)
        return config
    }

    /// Applies the model's profile-scoped state to the running
    /// core (settings, modes, pins, Main role) and re-resolves
    /// placement — the in-memory half of a profile save; the
    /// caller persists via `persistProfile(named:)`.
    ///
    /// `applyingModesFor` narrows which spaces have their MODE
    /// re-asserted; nil means every space, which is what a
    /// profile apply and a backup restore mean. A Settings Save
    /// passes the spaces the draft actually edited (#1179): a
    /// whole-profile re-assert there is Revert semantics wearing
    /// a Save label, and it destroys a standing temporary layout
    /// the save pill never counted. Everything else in this
    /// function is unscoped — the space list, the pins, the Main
    /// role and the settings are the draft's wholesale.
    public func applyProfileScopedState(
        from config: GuiConfig,
        applyingModesFor scope: Set<SpaceID>? = nil
    ) {
        // The engine's cached durations sync via
        // `TilingEngine.settings.didSet`, so the retile below
        // animates at the incoming duration, not a stale one
        // (#51 review).
        // Read before the draft's Spaces are made live (#1790).
        let temporaries = Set(liveTemporarySpaces)
        tiler.settings = config.settings
        // A GUI save is an explicit apply (§5): reseed the
        // session resize layer so an edited Layout Defaults
        // ratio visibly applies on every space (#458).
        clearSessionRatios { $0 = SessionRatios() }
        forgetStackFlips()  // #2771: a Settings save ends every flip
        // Ensure spaces in display order first (config.spaces
        // is the authoritative list, so insertion order matches
        // the user's chosen Spaces ordering). Any extras that
        // appear only in modes/pins/main get appended after.
        let inList = Set(config.spaces)
        var extra: Set<SpaceID> = []
        extra.formUnion(config.spaceModes.keys)
        extra.formUnion(config.spacePins.keys)
        extra.formUnion(config.mainSpaces)
        // A seed the draft declares is the user's now (#1175).
        retireHealedSpaces(declared: inList.union(extra))
        for space in config.spaces {
            state.workspaces.ensureSpace(space)
        }
        for space in extra.subtracting(inList) {
            state.workspaces.ensureSpace(space)
        }
        // `ensureSpace` early-returns for existing spaces, so
        // reconcile the live order to the GUI's display order:
        // a later live save (`buildProfile`) then captures the
        // same order `overwriteProfile` would — one order
        // representation across both save paths (#75/#55).
        state.workspaces.reorder(matching: config.spaces)
        // A space the model no longer references anywhere (list,
        // modes, pins, Main) was deleted in the Spaces tab — drop
        // it from live too, forwarding any windows, or the next
        // `buildProfile` would recapture it and it would reappear
        // on reload (#77). Same reconcile as an explicit
        // `load_profile`; survivors are exactly the set ensured
        // above, so the just-added extras are never pruned. The
        // sidecar half is closed by the caller — `persist`
        // rewrites gui.json when the space list changed
        // (`globalsChanged`) — so the cold-boot seed can't re-add
        // the dropped space; this path needs no direct mirror.
        // A held or temporary Space is never in the draft (#1507
        // ruling 5, #1790), so the Save must not read its absence
        // as a deletion.
        pruneSpaces(
            keeping: inList.union(extra).union(state.heldSpaces.keys)
                .union(temporaries),
            orderedBy: config.spaces,
            preferring: config.fallbackSpace
        )
        for space in state.workspaces.allSpaces
        where (scope?.contains(space.id) ?? true)
            && state.heldSpaces[space.id] == nil
            && !(temporaries.contains(space.id)
                && !inList.union(extra).contains(space.id))
        {
            setSpaceMode(
                space.id,
                config.spaceModes[space.id] ?? .bsp,
                keepingSizes: false
            )
        }
        spacePins = keepingPins(
            of: temporaries.subtracting(inList.union(extra)),
            over: runtimePins(config.spacePins)
        )
        mainSpaces = config.mainSpaces
        // A fallback pointing outside the edited space list is
        // meaningless — drop it rather than persist a dangling
        // reference (#68).
        fallbackSpace = config.fallbackSpace.flatMap {
            config.spaces.contains($0) ? $0 : nil
        }
        resolveSpaceDisplays()
        // Forced: this is an explicit settings apply, not an
        // AX-echo-driven refresh. Un-forced, the engine's
        // "already there" tolerance (±2 pt/edge) swallows
        // small edits — a 1 pt gap change moved every window
        // by ≤2 pt and visibly did nothing (#68).
        retile(pass: .apply)
        emitSpaceChange()
        // #1145: the incoming settings carry `desktop_reach`,
        // and this IS the Settings toggle's apply path — AFTER
        // the pins and `resolveSpaceDisplays()`, the topology
        // the carry's home-screen read rests on.
        refreshStickyReach()
    }

    /// Persists the model and applies it: writes `gui.json`,
    /// then reloads — the structured loader registers rules and
    /// keybindings directly from the sidecar (#55). `init.lua`
    /// is not touched.
    public func saveGuiConfig(_ config: GuiConfig) throws {
        // The save drops gui.json's retired pocket group, so an owed
        // crossing runs first (#2978); `adoptConfigIntoGui` has its own.
        Self.crossPocketVisibility(
            gui: guiConfigStore,
            profiles: profiles,
            log: onLog
        )
        try guiConfigStore.save(config)
        loadConfig()
        recheckHyperKey()  // #3550
    }

    /// Recovers the live keybindings as editable modes (#4): each
    /// bound combo plus its action text, sliced from the source
    /// file via `debug.getinfo`. Rows come back as `.custom`; the
    /// GUI classifies known catalog actions afterwards. Returns at
    /// least the default mode (empty when nothing is bound or the
    /// interpreter is unavailable).
    public func recoverKeybindings() -> [KeyLayer] {
        guard let lua else { return [KeyLayer.defaultLayer] }
        return KeybindingImporter.layers(
            from: keys,
            interpreter: lua,
            readFile: KeybindingImporter.readSource
        )
    }

    /// Migrates a hand-written config into GUI management: the
    /// settings, rules, and keybindings the seeded `gui.json` now
    /// owns are commented out as a dated backup, while harmless
    /// custom Lua (event hooks, helpers) is kept **live** so
    /// integrations keep firing (#355; no managed block is
    /// generated, #55). Gaps, layouts, rules, and keybindings
    /// carry over from the live (executed) state — bindings are
    /// recovered from the file via `recoverKeybindings`; any that
    /// can't be read back stay only in the commented backup.
    /// `classifying` sorts the recovered rows into actions (the GUI's
    /// catalog), after which each navigation action keeps one chord
    /// before the one write (#1807). Returns the seeded model now
    /// under GUI ownership and the chords it left out.
    @discardableResult
    public func adoptConfigIntoGui(
        classifying: (inout GuiConfig) -> Void
    ) throws -> (config: GuiConfig, dropped: [NavigationChords.Dropped]) {
        let original =
            (try? String(
                contentsOf: configURL,
                encoding: .utf8
            )) ?? ""
        var config = guiConfigSeed()
        classifying(&config)
        let dropped = NavigationChords.deduplicate(&config)
        // Before the ledger records a store that cannot land (#2325).
        if let refusal = guiConfigStore.newerFormat() { throw refusal }
        // The write drops gui.json's retired pocket group, and a
        // hybrid setup's load never crossed it (#2978, #3792).
        Self.crossPocketVisibility(
            gui: guiConfigStore,
            profiles: profiles,
            log: onLog
        )
        // The executed values travel with the rest (#1741).
        storeLiveAppWide()
        try guiConfigStore.saveIncludingBindings(config)
        stripLegacyAppWide()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let file = ManagedConfig.adopt(
            original: original,
            date: formatter.string(from: .now)
        )
        try FileManager.default.createDirectory(
            at: configDirectory,
            withIntermediateDirectories: true
        )
        try file.write(
            to: configURL,
            atomically: true,
            encoding: .utf8
        )
        loadConfig()
        // The reload reset the sparse tiling state and the
        // managed block no longer re-declares it (#36); put the
        // executed original's tiling back so adopt preserves
        // the live arrangement until it is saved as a profile.
        applyProfileScopedState(from: config)
        return (config, dropped)
    }
}
