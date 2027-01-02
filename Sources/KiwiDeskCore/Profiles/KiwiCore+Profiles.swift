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
            return saveProfileCommand(args)
        case "load_profile":
            return claimingProfileCommand(args, landed: "loaded") { name in
                try self.loadProfile(named: name)
            }
        case "delete_profile":
            return namedProfileCommand(args) { name in
                try self.deleteProfile(named: name)
            }
        case "set_default_profile":
            return setDefaultProfileCommand(args)
        case "list_profiles":
            return .ok(.array(profileRows()))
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

    /// Deletes the profile `name` and settles what is live without
    /// it; an error leaves the file and the desk as they were.
    public func deleteProfile(named name: String) throws {
        let wasLive = profiles.currentName == name
        try profiles.delete(name: name)
        // Before the monitor change, whose apply would end an owed
        // crossing with it.
        forgetAppWideCapture(of: name)
        handleMonitorChange()
        // After it, since a switch holds a Space released by then
        // again, for the profile it leaves (#4612); ahead of the
        // forget, which drops the sizes a released Space keeps.
        if releaseHolds(ofProfiles: { $0 == name }) { retile() }
        forgetArrangementSession(.profile(name))
        if wasLive, profiles.currentName == nil { dropOwnValues() }
        // A broken profile's issue clears with it.
        refreshConfigIssues()
    }

    /// A save or load: answers with the profiles that lost the
    /// connected combination to it (#1530). `landed` leads the error
    /// of one that worked while another profile kept the set (#4089).
    func claimingProfileCommand(
        _ args: [JSONValue],
        landed: String,
        _ body: (String) throws -> [String]
    ) -> CommandResponse {
        var released: [String] = []
        var kept: ProfileClaimFailed?
        let response = namedProfileCommand(args) { name in
            do {
                released = try body(name)
            } catch let claim as ProfileClaimFailed {
                kept = claim
            }
        }
        if let kept { return .fail("\(landed): \(kept)") }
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
    /// live `spacePins` — the composed-placement primitive behind
    /// `apply(composed:)`. A space assigned to the main display (or
    /// unassigned) stays unpinned and follows main (#3805); the rest
    /// pin to their display's fingerprint.
    func adoptComposedPlacement(
        _ composed: ProfileComposition.Composed,
        keepingPinsOf temporaries: Set<SpaceID>
    ) {
        spacePins = keepingPins(
            of: temporaries,
            over: composedPlacement(composed)
        )
    }

    /// Snapshot of the current configuration as a new profile
    /// carrying only the live monitor set. The live space order
    /// from `allSpaces` is captured as the profile's stored
    /// order (#75) so the Spaces list round-trips unchanged.
    /// `modes` is REQUIRED — see `persistProfile`. Dense over
    /// the LIVE spaces either way, which is only correct because
    /// the caller has already reconciled them (a GUI save runs
    /// `applyProfileScopedState` first).
    /// `isStarterSetup` is true only for the seed and a Standard's
    /// apply of the Starter, never a user save (#485, #3644).
    func buildProfile(
        name: String,
        modes overrides: [SpaceID: LayoutMode]?,
        isStarterSetup: Bool
    ) -> Profile {
        buildProfile(
            name: name,
            from: liveCapture(modes: overrides, name: name),
            isStarterSetup: isStarterSetup
        )
    }

    /// `capture` as a new profile on the live monitor set.
    func buildProfile(
        name: String,
        from capture: ProfileCapture,
        isStarterSetup: Bool
    ) -> Profile {
        // A set another profile holds keeps its stored order when
        // this one takes it (#3647, owner 2026-11-26).
        // A renumber stands for the live order the pins took (#3647).
        let set =
            sessionScreenOrder == nil
            ? heldLiveSet ?? liveMonitorSet : liveMonitorSet
        // The pins are numbered as they were live, the fit included.
        let pinOrder =
            sessionScreenOrder ?? liveFittedScreenOrder ?? set.order
        var profile = Profile(
            name: name,
            monitorSets: [set],
            spaceMonitorMap: pinOrder.storing(
                runtime: capture.pins,
                over: ScreenPins()
            ),
            isStarterSetup: isStarterSetup,
            spaces: capture.spaces,
            fallbackSpace: capture.fallbackSpace.flatMap {
                capture.spaces.contains($0) ? $0 : nil
            },
            spaceModes: capture.modes,
            settings: capture.settings,
            look: lookReference(saving: capture.settings)
        )
        profile.lineups = capture.lineups
        return profile
    }

    // The non-adopting edit writes (`overwriteProfile`,
    // `copyProfile`) and their shared transform live in
    // `KiwiCore+ProfileEdit.swift` (#18/#82).

    /// The whole-live snapshot wrote the temporary Spaces into
    /// the profile now live, which declares them (#1790); an open
    /// draft's baseline follows the file.
    func adoptedWholeLive(_ name: String) {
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
