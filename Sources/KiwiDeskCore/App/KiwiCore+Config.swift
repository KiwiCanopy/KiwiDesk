import Foundation

/// init.lua loading and declarative config globals.
extension KiwiCore {
    /// The reload itself; `KiwiCore.reload(keeping:)` is its one
    /// caller.
    func loadConfigBody(_ kept: [SpaceID: LayoutMode]) {
        // A load may move who owns the setup, which a lens's reach
        // reads (#2103 ruling 40).
        defer { liveProfileChanged() }
        // A lens init.lua turns on opens nothing (#3122), and a Space
        // it makes is declared, not made by an act (#3805).
        let wasLoading = configLoading
        configLoading = true
        defer { configLoading = wasLoading }
        // #1790: `init.lua`'s Spaces are undeclared until its run
        // returns, so nothing is retired meanwhile.
        profiles.arrangementInFlight += 1
        defer { profiles.arrangementInFlight -= 1 }
        // First: the flags it seeds from were read at launch (#3648).
        profiles.seedLastProfiles()
        // Ahead of every gui.json write, which drops the group it
        // reads (#2978).
        crossPocketVisibility()
        // Before the settle, which may rewrite a profile file the
        // #1741 crossing still has to read.
        prepareAppWide()
        prepareSharedLook()
        // #1530's one-time settle, owed from when the manager was
        // made — before any reader could stamp a file.
        if profiles.owesSetSettle {
            settleSharedSets()
        }
        bus.resetLuaCallbacks()
        installedKeybindings = nil
        keys.reset()
        desktopBindings = [:]
        resetDeclarativeState()
        forgetStackFlips()  // #2771: a config load ends them
        defersWindowRuleReconcile = true
        defer { defersWindowRuleReconcile = false }
        var issues: [ConfigIssue] = []
        guard let fresh = LuaInterpreter() else {
            onLog("failed to create Lua VM")
            clipboard.abandonConfigLoad()
            // The panel must stay complete even when the
            // config system is at its most broken: report the
            // sidecar and profile problems alongside the VM
            // failure.
            issues.append(
                ConfigIssue(
                    source: "init.lua",
                    kind: .luaVMUnavailable
                )
            )
            if guiConfigStore.exists, !guiConfigIsNewer,
                guiConfigStore.load() == nil
            {
                issues.append(unreadableSidecarIssue)
            }
            configLoadIssues = issues
            refreshConfigIssues()
            // The tail that would resolve the behaviour families is
            // not reached: their defaults, the profile's overrides
            // dropped with the rest of its state on this branch.
            applyBehaviorOverrides(base: nil, profile: nil)
            return
        }
        lua = fresh
        bus.lua = fresh
        keys.lua = fresh
        registerLuaAPI(on: fresh)

        // Seed a default gui.json so the boot is GUI-managed with
        // the default profile, spaces, and shortcuts (#91) —
        // without a sidecar the structured loader is a no-op and a
        // fresh install would boot with zero shortcuts. This also
        // covers an init.lua that carries only harmless custom Lua
        // (e.g. sketchybar event hooks): it declares no managed
        // settings, so it should still get the GUI defaults and
        // keep firing its hooks, rather than booting to a bare
        // single space (#354). Skip only when init.lua declares
        // managed settings of its own (Lua-owned until adopted —
        // seeding would let the GUI defaults override the user's
        // Lua settings) or a sidecar already exists. Read the
        // user's file *before* ensureDefaultConfig writes the
        // all-comment starter template (which declares nothing).
        let luaOwnsSettings = configDeclaresManagedSettings
        ensureDefaultConfig()
        // No sidecar yet and no Lua-owned settings: seed gui.json
        // (space list + scaled shortcuts). Unchanged from before —
        // this also re-seeds on a reload of a Lua config that has
        // no gui.json, which is harmless.
        let seedGuiConfig = !guiConfigStore.exists && !luaOwnsSettings
        if seedGuiConfig {
            try? guiConfigStore.save(guiConfigSeed())
            // The Starter seed's save elects the shared look NOW
            // (#1952), so its crossing must be owed; #1741 has no
            // legacy file to cross yet and ends at the relaunch's
            // first profile apply (#4009).
            prepareSharedLook()
        }
        // The starter setup's profile-scoped half is materialized
        // (once displays are known, below) only on a TRULY fresh
        // install — no profile of any kind exists yet — so a Lua
        // config that already saved a profile keeps it and is never
        // handed a Starter profile (#466).
        let seedStarterProfile =
            seedGuiConfig && profiles.list().isEmpty
        // Typo-guard hits are recorded only for the chunk run:
        // a guarded unknown call is non-fatal, so it must land
        // here as an issue to stay visible (#39).
        var typos: [ConfigIssue] = []
        // The run's writes, against #3615's override rows.
        let beforeLua = keepDocument
        luaAreaSplits.beginLoad()  // settled at the tail (#3573)
        clipboard.beginConfigLoad()
        appVerbs.ranInitLua = try? Data(contentsOf: configURL)
        let declaredOrder = recordingSpaceReferences {
            typos = recordingTypoIssues {
                let run = fresh.runFile(configURL, as: .body)
                if case .failure(let error) = run {
                    onLog("init.lua error: \(error)")
                    luaAreaSplits.abandonLoad()
                    clipboard.abandonConfigLoad()
                    issues.append(
                        ConfigIssue(
                            source: "init.lua",
                            kind: .luaError("\(error)")
                        )
                    )
                }
            }
        }
        clipboard.finishConfigLoad()  // nothing after a failed run
        initDeclaredSpaces = Set(declaredOrder)
        issues.append(contentsOf: typos)
        // One read for the load body's three readers below (#4009);
        // a reader ahead of the Lua run, a profile apply and every
        // writer read the file themselves.
        let sidecar = guiConfigStore.load()
        // A sidecar that no longer decodes hides the user's rules
        // from the editor and the loader: half-loaded, so shown.
        if guiConfigStore.exists, !guiConfigIsNewer, sidecar == nil {
            issues.append(unreadableSidecarIssue)
        }
        // Two mutually exclusive config owners (#55, O7):
        // GUI-managed configs load rules + keybindings directly
        // from gui.json via the structured loader; hand-written
        // (or foreign-Lua) configs keep their Lua-declared
        // globals via applyConfigGlobals. A stale managed block
        // from an earlier version still executes its binds —
        // the structured reset makes them inert (O6).
        // Keybindings resolve against the profile active NOW;
        // a profile applied later (reapplyActiveProfileState /
        // applyDesktopBinding below) re-registers with its
        // own override via apply(profile:) (#55 phase 6).
        let luaSet: JSONValue
        if isGuiManaged {
            luaSet = luaRunDocument
            applyStructuredConfig(sidecar)
            // Seed GUI-only spaces before the active profile
            // (below) or a monitor change ensures its own on
            // top — a bare sidecar space would otherwise never
            // enter live and would drop on reload (#77).
            seedGuiSpaces(sidecar)
        } else {
            applyConfigGlobals(from: fresh)
            captureLuaKeybindings(from: fresh)
            applyLuaSpaceOrder(declaredOrder)
            // Its globals are Lua's own too.
            luaSet = luaRunDocument
        }
        // Lua declarations are only the global base. Put the
        // active profile's tiling and sparse behavior overrides
        // back on top, then drop a split init.lua stopped
        // declaring, before the native-Space binding's final say.
        let reapplied = reapplyActiveProfileState()
        settleLuaAreaSplits(kept: !reapplied)
        // Ahead of the binding's final say, which may load another
        // profile with modes of its own (#3987).
        restoreKeptModes(kept)
        // Not a later binding's apply (#3615 ruling).
        issues += luaOverriddenIssues(beforeLua, luaSet, reapplied: reapplied)
        // The current Desktop may carry a binding that
        // the config just (re)declared. Window-rule reconcile
        // stays deferred until this final profile wins. A
        // config load holds no switch snapshot, so it reads the
        // authority live (#888) — reading rather than stamping,
        // the way every non-ruled caller does (#1147). On a cold
        // boot no display is known yet, so the binding WAITS
        // here and the boot scan's first `.displaysChanged` is
        // the door that loads it (#1394,
        // `DesktopBindingFitTests` ▸ `bootDisplayEventFiresIt`).
        applyDesktopBinding(
            in: desktopMemory.readDesktops(),
            cause: .event
        )
        defersWindowRuleReconcile = false
        // Re-sync every app once against the FINAL effective
        // rules, or verdicts stay stale until an AX event (#164).
        eventLoop.reconcileAll()
        // Author the starter setup's "Starter" profile (modes,
        // pins, tuning). It reads displays from NSScreen itself
        // (the event loop hasn't published them yet) and runs
        // before the loop's first monitor change, which then
        // matches and keeps it (#466). First-run-only.
        if seedStarterProfile {
            seedFirstRunStarterProfile()
        }
        retirePlaceholderSpace()
        applyGestures(
            profile: mouse.gestures.profileOverride,
            scrollProfile: mouse.scroll.profileOverride
        )
        retile()
        // Publish what this load could not apply (#68): the
        // Lua/sidecar problems above plus any profile JSON
        // that no longer decodes.
        configLoadIssues = issues
        refreshConfigIssues()
    }

    private var unreadableSidecarIssue: ConfigIssue {
        ConfigIssue(
            source: "gui.json",
            kind: .guiConfigUnreadable
        )
    }

    /// Clears every setting the config declares *sparsely* so a
    /// reload is authoritative, not additive: the writer omits
    /// deleted entries (removed app/float rules, gap or
    /// placement or minimum size overrides, a space reverted to `bsp`, a
    /// cleared space icon or fallback space), and without this
    /// reset the stale live value would survive.
    /// Fully-emitted settings (global gaps, min size, per-layout
    /// params) are always overwritten, so they need no reset.
    private func resetDeclarativeState() {
        state.appRules = [:]
        state.titledAppRules = TitledSpaceRules()
        globalRuleBase.liveFloatAutomatically = nil
        // The guess stays: the load's tail judges the one it builds
        // against the live one, once.
        installFloatRules(FloatRules([], guess: eventLoop.floatRules.guess))
        eventLoop.ignoreRules = IgnoreRules([])
        globalRuleBase.appRules = [:]
        globalRuleBase.titledAppRules = [:]
        globalRuleBase.floatRules = []
        globalRuleBase.ignoreRules = []
        globalRuleBase.tileRules = []
        globalRuleBase.floatAutomatically = FloatGuess.enabledByDefault
        // `init.lua`'s scroll_gesture verbs declare the base anew;
        // the load's tail configures the tap once.
        resetScrollGestureInputs()
        resetGestureInputs()
        spaceHistory.base = .defaultKind
        spaceHistory.profileOverride = nil
        modeCycle = ModeCycleState()
        focusWrap = FocusWrapState()
        tiler.settings.gapsOverride = [:]
        tiler.settings.minWindowSizeOverride = [:]
        tiler.settings.maximize.shareOverride = [:]
        tiler.settings.maximize.anchorOverride = [:]
        tiler.settings.placementOverride = [:]
        tiler.settings.tiling.startOverride = [:]
        tiler.settings.spaceIcons = [:]
        fallbackSpace = nil
        lineups.resetSession()  // re-declared by this load (#3821)
        // Read while `init.lua`'s last Spaces still count (#1790).
        let temporaries = Set(liveTemporarySpaces)
        initDeclaredSpaces = []
        heldScreenCalls = []
        // The session resize layer reseeds on reload (#458):
        // the config about to apply is the new truth, and a
        // shadowing session value would make an edited ratio
        // visibly do nothing (§5 forced-retile rationale).
        clearSessionRatios { $0 = SessionRatios() }
        // A held or temporary Space's mode is its own, never the
        // config's (#1507, #1790): no reload redeclares it, so
        // none resets it.
        for space in state.workspaces.allSpaces
        where space.mode != .bsp
            && configResetsMode(of: space.id, temporaries: temporaries)
        {
            setSpaceMode(space.id, .bsp, keepingSizes: false)
        }
    }

    /// Applies declarative globals after the config ran.
    private func applyConfigGlobals(from lua: LuaInterpreter) {
        if case .array(let rules) = lua.global("float_rules") {
            installFloatRules(
                FloatRules(
                    rules.compactMap(\.stringValue),
                    guess: eventLoop.floatRules.guess
                )
            )
        }
        let tileRules: [String]
        if case .array(let rules) = lua.global("tile_rules") {
            tileRules = rules.compactMap(\.stringValue)
        } else {
            tileRules = []
        }
        if case .array(let rules) = lua.global("ignore_rules") {
            eventLoop.ignoreRules = IgnoreRules(
                rules.compactMap(\.stringValue)
            )
        }
        if case .table(let rules) = lua.global("app_rules") {
            var mapped: [String: SpaceID] = [:]
            for (app, value) in rules {
                if let space = value.stringValue {
                    // Keyed by bundle id, lower-cased to match
                    // the normalized `ManagedWindow.appBundleID`
                    // (case-insensitive, like LaunchServices).
                    mapped[app.lowercased()] = SpaceID(space)
                }
            }
            state.appRules = mapped
        }
        if case .table(let rules) = lua.global("titled_app_rules") {
            var mapped: [String: SpaceID] = [:]
            for (rule, value) in rules {
                if let space = value.stringValue {
                    mapped[AppTitleRule.normalizedRule(rule)] = SpaceID(space)
                }
            }
            state.titledAppRules = TitledSpaceRules(mapped)
        }
        captureGlobalWindowRuleBase(
            appRules: state.appRules,
            titledAppRules: state.titledAppRules.rawRules,
            floatRules: eventLoop.floatRules.rawRules,
            ignoreRules: eventLoop.ignoreRules.rawRules,
            tileRules: tileRules,
            // `set_float_automatically` wrote the base as it ran.
            floatAutomatically: globalRuleBase.floatAutomatically
        )
        installFloatRules(
            FloatRules(
                eventLoop.floatRules.rawRules,
                guess: globalRuleBase.guess(
                    tileRules: globalRuleBase.tileRules
                )
            )
        )
    }
}
