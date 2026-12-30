import Foundation

/// The profile writes that adopt what they wrote: `save_profile`'s
/// whole-live snapshot and the Settings Save's draft commit.
extension KiwiCore {
    /// Persists the live configuration under `name`: an
    /// existing profile is updated (settings overwritten, the
    /// live monitor set added or refreshed), a new name creates
    /// a profile with only the live set. A Save at a screen count
    /// the profile does not know adds it (#3644). Either way the
    /// profile claims the live set; returns the profiles that lost
    /// it (#1530). A user save never writes the Starter: an existing
    /// one refuses, and a new name while the Starter is loaded
    /// starts from `starterTemplate` (#3644 ▸ newcomers ruling 5);
    /// off any other profile it takes the own values that one stores
    /// (#4509), and so does another profile that exists (#4519).
    ///
    /// `modes` is REQUIRED so every call site chooses (the
    /// `forceRetile` pattern, §5). Nil means capture live —
    /// `save_profile`'s "write down what is on screen", temporary
    /// Spaces included (#1790) — a heal seed only into a profile
    /// the save creates (#3807); Keep is `keepLayouts`. A Settings
    /// Save is never this door but `commitDraft` (#4072).
    @discardableResult
    public func persistProfile(
        named name: String,
        modes: [SpaceID: LayoutMode]?
    ) throws -> [String] {
        let claim = try landing {
            try persistProfile(
                named: name,
                capture: liveCapture(modes: modes, name: name),
                renamedSpaces: [:]
            )
        }
        // Owed by the write, so a failed claim skips it no more than
        // a Save does.
        if modes == nil { adoptedWholeLive(name) }
        return try claim.get()
    }

    /// The one writer under `persistProfile(named:modes:)` and
    /// `commitDraft`. `applying` runs once the file is written. A
    /// claim that failed is thrown last, so the profile that landed
    /// is settled like any other.
    func persistProfile(
        named name: String,
        capture: ProfileCapture,
        renamedSpaces: [SpaceID: SpaceID],
        applying: () -> Void = {}
    ) throws -> [String] {
        // A renumber goes with the live arrangement it numbers.
        let carried = sessionScreenOrder
        let stored = try? profiles.read(name: name)
        if let stored { try refuseStarterSave(stored) }
        let template = stored == nil ? starterTemplate(named: name) : nil
        let rebuilds = stored == nil && profiles.list().contains(name)
        guard var existing = stored ?? template else {
            var built = buildProfile(
                name: name,
                from: capture,
                isStarterSetup: false
            )
            if let own = ownValueSource(profiles.currentName) {
                built.takeOwnValues(of: own)
            }
            let claim = try landing {
                try saveProfile(built, applying: applying)
            }
            if rebuilds { logRebuilt(name) }
            // Save as New is deliberate; a Save of an existing
            // profile never records (owner, 2026-11-27).
            recordLastUsed(named: name, count: liveFingerprints.count)
            settleSessionScreenOrder(carried, savedAs: built)
            recordLookWrite(of: built)
            refreshConfigIssues()
            return try claim.get()
        }
        existing.carryPins(renamed: renamedSpaces)
        let live = liveMonitorSet
        let count = live.monitors.count
        // A Save at any screen count adds the connected setup (#3644).
        // A set ANOTHER profile owns stays with it: the live profile
        // is on those screens through a binding or a set moved away
        // by hand, and a save takes nothing (owner, 2026-09-23) —
        // save a count it does not know, which it keeps as dormant
        // with the arrangement it ran. Its pins are numbered in the
        // order of the set it holds, or of the one it takes now
        // (#3647).
        let owned = holdsLiveSet(existing)
        let storesSetup = storesLiveSetup(existing)
        if storesSetup {
            if owned {
                existing.upsert(live, reordering: carried != nil)
            } else {
                existing.admit(count: count)
            }
            existing.storePins(
                capture.pins,
                through: carried ?? screenOrder(for: existing)
            )
        }
        let fresh = buildProfile(
            name: name,
            from: capture,
            isStarterSetup: false
        )
        existing.spaces = fresh.spaces
        existing.fallbackSpace = fresh.fallbackSpace
        existing.spaceModes = fresh.spaceModes
        existing.lineups = fresh.lineups
        existing.unpinUnlisted()
        existing.settings = fresh.settings
        if stored != nil, profiles.currentName != name {
            let source = try loadedOwnValues()
            existing.takeOwnValues(of: source)
            // Or a target that follows would land the live look as the
            // shared one (#4520). As stored: `fresh` is never a
            // follower while `init.lua` owns the config.
            existing.look = source.map(\.look) ?? fresh.look
        }
        existing.savedAt = .now
        let claim = try landing {
            try saveProfile(existing) {
                // It stored Later's arrangement as the profile's own.
                if storesSetup { endSessionArrangement(for: name) }
                applying()
            }
        }
        if rebuilds { logRebuilt(name) }
        if template != nil {
            recordLastUsed(named: name, count: liveFingerprints.count)
        }
        settleSessionScreenOrder(carried, savedAs: existing)
        recordLookWrite(of: existing)
        // Re-saving repairs an unreadable profile — clear its
        // issue without waiting for a config reload (#68).
        refreshConfigIssues()
        return try claim.get()
    }

    /// A Settings Save of the LIVE target (#1179): writes `config`
    /// to `name` and only then applies it, so a write that throws
    /// leaves live, the file and the draft as they were (#4072).
    /// `edited` scopes the modes applied; the file takes the draft's.
    /// `screenOrder` is the draft's renumber of the connected screens
    /// (#3647 ▸ lane 2). `renamedSpaces` carries stored pins and
    /// `liveRenames` the live Spaces: only the second names one that
    /// took a deleted Space's name. A thrown `ProfileClaimFailed`
    /// means the Save itself landed. A landed Save mirrors the Space
    /// list into `gui.json` (#4071); where that file refuses, the next
    /// landed Save repairs it, and a relaunch before then seeds the old
    /// list.
    @discardableResult
    public func commitDraft(
        _ config: GuiConfig,
        toProfile name: String,
        applyingModesFor edited: Set<SpaceID>,
        screenOrder: ScreenOrder? = nil,
        renamedSpaces: [SpaceID: SpaceID] = [:],
        liveRenames: [SpaceID: SpaceID]
    ) throws -> [String] {
        // The draft's pins are numbered in its own order, so the
        // order stands for the write. The screens' splits follow it
        // only in the apply's resolve: rebuilding them moves Spaces.
        let prior = profiles.sessionScreenOrder
        if let screenOrder {
            profiles.setSessionScreenOrder(
                screenOrder,
                for: profiles.currentName
            )
        }
        var landed = false
        defer {
            if landed {
                syncGuiSpacesToLive()
            } else if screenOrder != nil {
                profiles.setSessionScreenOrder(
                    prior?.order,
                    for: prior?.profile
                )
            }
        }
        let capture = draftCapture(config)
        // Read before the write: it can give the screens an order of
        // their own, and the draft's numbers are in this one (#3647).
        let pins = runtimePins(config.spacePins)
        return try persistProfile(
            named: name,
            capture: capture,
            renamedSpaces: renamedSpaces
        ) {
            landed = true
            // Ahead of the prune, which would drop a renamed Space
            // and send its windows to the fallback (#4362).
            renameLiveSpaces(liveRenames)
            applyProfileScopedState(
                from: config,
                applyingModesFor: edited,
                pins: pins
            )
        }
    }

    /// `write`, with a claim that failed after the profile landed
    /// held back for the caller to throw last.
    func landing<Answer>(
        _ write: () throws -> Answer
    ) throws -> Result<Answer, ProfileClaimFailed> {
        do {
            return .success(try write())
        } catch let failure as ProfileClaimFailed {
            return .failure(failure)
        }
    }
}
