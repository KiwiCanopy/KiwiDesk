import Foundation

/// Thrown when a profile save cannot honor the live monitors.
enum ProfileSaveError: Error, CustomStringConvertible {
    case screenCountMismatch(expected: Set<Int>, live: Int)

    var description: String {
        switch self {
        case .screenCountMismatch(let expected, let live):
            return
                "profile is for \(Profile.spelled(expected)) screen(s), "
                + "\(live) connected"
        }
    }
}

/// Profile commands and monitor-change handling (#36/#53).
extension KiwiCore {
    // MARK: - Commands

    func profileCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "save_profile":
            return claimingProfileCommand(args) { name in
                // The whole-live snapshot (#1179, #1790).
                try self.persistProfile(named: name, modes: nil)
            }
        case "load_profile":
            return claimingProfileCommand(args) { name in
                try self.loadProfile(named: name)
            }
        case "delete_profile":
            return namedProfileCommand(args) { name in
                try self.profiles.delete(name: name)
                self.forgetSessionRatios(under: .profile(name))  // #2921
                // #1230: a deleted profile's partitioning has
                // nothing left to describe. Before the monitor
                // change, which may apply another profile.
                self.state.profilePartitioning.forget(name)
                self.forgetAppWideCapture(of: name)
                self.handleMonitorChange()
                // A broken profile's issue clears with it.
                self.refreshConfigIssues()
            }
        case "set_default_profile":
            return namedProfileCommand(args) { name in
                let profile = try self.profiles.read(name: name)
                let connected = self.liveFingerprints.count
                // Files under the connected count, any profile
                // (#3644); with no screen known, its one count.
                guard
                    let count = connected > 0
                        ? connected
                        : profile.filingCount(connected: connected)
                else {
                    throw ProfileSaveError.screenCountMismatch(
                        expected: profile.screenCounts,
                        live: connected
                    )
                }
                try self.profiles.setDefault(name: name, count: count)
            }
        case "list_profiles":
            return .ok(
                .array(
                    profiles.list().map { .string($0) }
                )
            )
        case "get_profile_status":
            return .ok(
                .object([
                    "name": profiles.currentName.map {
                        .string($0)
                    } ?? .null,
                    "standard": profiles.currentStandard.map {
                        .string($0)
                    } ?? .null,
                    "isDirty": .bool(profiles.isDirty),
                ])
            )
        default:
            return .fail("unknown command: \(command)")
        }
    }

    /// A save or load: answers with the profiles that lost the
    /// connected combination to it (#1530).
    private func claimingProfileCommand(
        _ args: [JSONValue],
        _ body: (String) throws -> [String]
    ) -> CommandResponse {
        var released: [String] = []
        let response = namedProfileCommand(args) { name in
            released = try body(name)
        }
        guard response.isSuccess,
            let name = args.first?.stringValue
        else { return response }
        return Self.claimResponse(released, claimant: name)
    }

    private func namedProfileCommand(
        _ args: [JSONValue],
        _ body: (String) throws -> Void
    ) -> CommandResponse {
        guard let name = args.first?.stringValue,
            !name.isEmpty
        else {
            return .fail("expected profile name")
        }
        do {
            try body(name)
            return .ok()
        } catch {
            return .fail("\(error)")
        }
    }

    // MARK: - Building / persisting

    /// Writes a composed layout's positional `assignment` into the
    /// live `spacePins` + `mainSpaces` — the composed-placement
    /// primitive behind `apply(composed:)`. A space assigned to the
    /// main display (or unassigned) takes the Main role; the rest
    /// pin to their display's fingerprint. Every composed apply
    /// relies on it: the resolve's fallback is the frozen plan by
    /// Space number (`SpacePlacement.numberedPlan`, #3294), which no composed
    /// plan — the starter's, a preset's — needs to match (#485).
    func adoptComposedPlacement(
        _ composed: ProfileComposition.Composed,
        keepingPinsOf temporaries: Set<SpaceID>
    ) {
        let placement = composedPlacement(composed)
        spacePins = keepingPins(of: temporaries, over: placement.pins)
        mainSpaces = Set(placement.mains)
    }

    /// Snapshot of the current configuration as a new profile
    /// carrying only the live monitor set. The live space order
    /// from `allSpaces` is captured as the profile's stored
    /// order (#75) so the Spaces list round-trips unchanged.
    /// `modes` is REQUIRED — see `persistProfile`. Dense over
    /// the LIVE spaces either way, which is only correct because
    /// the caller has already reconciled them (a GUI save runs
    /// `applyProfileScopedState` first).
    func buildProfile(
        name: String,
        modes overrides: [SpaceID: LayoutMode]?
    ) -> Profile {
        // The whole-live snapshot takes every temporary Space; a
        // draft commit only the ones its draft lists — about to
        // be declared — and a held one neither (#1790).
        let extra =
            overrides.map { Set($0.keys) } ?? Set(liveTemporarySpaces)
        let captured = capturedSpaces(alsoOf: extra)
        let liveSpaces = captured.map(\.id)
        // A caller's modes are filtered to the captured Spaces
        // here, so no capture site can save a held one (#1507).
        let modes =
            overrides?.filter { liveSpaces.contains($0.key) }
            ?? Dictionary(
                uniqueKeysWithValues: captured.map { ($0.id, $0.mode) }
            )
        // A set another profile holds keeps its stored order when
        // this one takes it (#3647, owner 2026-11-26).
        // A renumber stands for the live order the pins took (#3647).
        let set =
            sessionScreenOrder == nil
            ? heldLiveSet ?? liveMonitorSet : liveMonitorSet
        // The pins are numbered as they were live, the fit included.
        let pinOrder =
            sessionScreenOrder ?? liveFittedScreenOrder ?? set.order
        return Profile(
            name: name,
            monitorSets: [set],
            spaceMonitorMap: pinOrder.storing(
                runtime: capturedPins(alsoOf: extra),
                over: ScreenPins()
            ),
            mainSpaces: mainSpaces.sorted { $0.raw < $1.raw },
            // Carry the starter-setup identity when the live
            // layout IS that setup (#485): the transient Starter
            // Standard sets `currentStandard`, so a first save of
            // it stays a baseline that re-scales on later display
            // changes. `applyStandard` adopts the standard before
            // this, so the preset path is covered here too; a
            // save-as-new copy (which reads, not builds) is not.
            isStarterSetup: profiles.currentStandard
                == StarterSetup.name,
            spaces: liveSpaces,
            fallbackSpace: fallbackSpace.flatMap {
                liveSpaces.contains($0) ? $0 : nil
            },
            spaceModes: modes,
            settings: tiler.settings,
            look: lookReference(forNew: liveLookReference)
        )
    }

    /// Persists the live configuration under `name`: an
    /// existing profile is updated (settings overwritten, the
    /// live monitor set added or refreshed), a new name creates
    /// a profile with only the live set. A Save at a screen count
    /// the profile does not know adds it (#3644). Either way the
    /// profile claims the live set; returns the profiles that lost
    /// it (#1530).
    ///
    /// `modes` is REQUIRED so every call site chooses (the
    /// `forceRetile` pattern, §5). Nil means capture live —
    /// `save_profile`'s "write down what is on screen", temporary
    /// Spaces included (#1790); Keep is `keepLayouts`. A Settings
    /// Save passes its draft's modes, dense over the live
    /// spaces, because that write commits what was edited and a
    /// standing temporary layout is not in it (#1179).
    @discardableResult
    public func persistProfile(
        named name: String,
        modes: [SpaceID: LayoutMode]?,
        renamedSpaces: [SpaceID: SpaceID] = [:]
    ) throws -> [String] {
        // A renumber goes with the live arrangement it numbers.
        let carried = sessionScreenOrder
        guard var existing = try? profiles.read(name: name)
        else {
            let built = buildProfile(name: name, modes: modes)
            let released = try saveProfile(built)
            // Save as New is deliberate; a Save of an existing
            // profile never records (owner, 2026-11-27).
            recordLastUsed(named: name, count: liveFingerprints.count)
            settleSessionScreenOrder(carried, savedAs: built)
            recordLookWrite(of: built)
            refreshConfigIssues()
            if modes == nil { adoptedWholeLive(name) }
            return released
        }
        let extra = modes.map { Set($0.keys) } ?? Set(liveTemporarySpaces)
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
        let owned =
            existing.set(matching: live.monitors) != nil
            || !isOwnedElsewhere(live.monitors, than: name)
        if owned || !existing.knows(count: count) {
            if owned {
                existing.upsert(live, reordering: carried != nil)
            } else {
                existing.admit(count: count)
            }
            existing.storePins(
                capturedPins(alsoOf: extra),
                through: carried ?? screenOrder(for: existing)
            )
            // It stored Later's arrangement as the profile's own.
            endSessionArrangement(for: name)
        }
        let fresh = buildProfile(name: name, modes: modes)
        existing.spaces = fresh.spaces
        existing.fallbackSpace = fresh.fallbackSpace
        existing.spaceModes = fresh.spaceModes
        existing.mainSpaces = fresh.mainSpaces
        existing.unpinUnlisted()
        existing.settings = fresh.settings
        existing.savedAt = .now
        let released = try saveProfile(existing)
        settleSessionScreenOrder(carried, savedAs: existing)
        recordLookWrite(of: existing)
        // Re-saving repairs an unreadable profile — clear its
        // issue without waiting for a config reload (#68).
        refreshConfigIssues()
        if modes == nil { adoptedWholeLive(name) }
        return released
    }

    // The non-adopting edit writes (`overwriteProfile`,
    // `copyProfile`) and their shared transform live in
    // `KiwiCore+ProfileEdit.swift` (#18/#82).

    /// The whole-live snapshot wrote every temporary Space into
    /// the profile now live, which declares them (#1790); an open
    /// draft's baseline follows the file.
    private func adoptedWholeLive(_ name: String) {
        profiles.onCapturedLive(name, .wholeLive)
    }

    /// Whether `name` is the layout currently on screen — it is
    /// the active profile, or a native Space bound to it is the
    /// active one and the binding fits (#1394) — so a
    /// non-adopting edit should hot-reload it (#18).
    ///
    /// COST: the bound arm reads the profile file, so this is a
    /// per-Save query, never a per-render one.
    public func isProfileInEffect(_ name: String) -> Bool {
        if profiles.currentName == name { return true }
        // A query, so it READS the topology rather than stamping
        // it, and asks under both of the Desktop's keys (#1147).
        guard
            let binding = mainDesktopBinding(
                in: desktopMemory.readDesktops()
            ),
            case .success(let pick) = boundProfile(of: binding)
        else { return false }
        return pick.profile.name == name
    }

    /// Re-applies `name` to the live layout after an in-effect
    /// edit. The active profile re-applies in place — the apply
    /// re-asserts the name it already holds, and re-judges the
    /// #36 fit against the freshly-written JSON; a profile merely
    /// bound to the active native Space re-resolves through the
    /// shared monitor-change path so the binding picks up that
    /// JSON (#18).
    public func reapplyIfInEffect(_ name: String) {
        // A saved profile's sizes end on every Desktop, by its key
        // (#2921 ruling 6), whether or not it is in effect.
        forgetSessionRatios(under: .profile(name))
        guard isProfileInEffect(name) else { return }
        if profiles.currentName == name,
            let fresh = try? profiles.read(name: name)
        {
            // Explicit re-apply of an in-effect edit; prunes so a
            // deleted space leaves live now, not at the next
            // load_profile (#77). Bound branch below keeps
            // monitor-change's no-prune-on-reconnect rule.
            apply(
                profile: fresh,
                cause: .edit
            )
        } else {
            handleMonitorChange()
        }
    }
}
