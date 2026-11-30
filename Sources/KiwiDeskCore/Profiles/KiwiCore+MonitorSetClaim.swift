import Foundation

/// A monitor set another profile could take (#1530): its
/// monitors, the profile holding it now, and whether it is the
/// connected one.
public struct ClaimableMonitorSet: Equatable, Sendable {
    public let monitors: [String]
    public let owner: String?
    public let isConnected: Bool
}

/// The doors through which a profile claims a monitor set
/// (#1530): a save or create of the live arrangement, a load, and
/// the Profiles page's pick. Boot, monitor-change matching and a
/// Desktop binding's load never claim.
extension KiwiCore {
    /// The connected monitors' fingerprints — the one reading of
    /// the live set every profile door takes.
    var liveFingerprints: [String] {
        state.workspaces.allDisplays.map(\.fingerprint)
    }

    /// The live Screen pins, numbered as the draft stores them —
    /// what a pick onto the loaded profile leaves live, for the
    /// draft to follow (#3647).
    public var livePins: [SpaceID: ScreenSlotKey] { storedPins() }

    /// Whether `monitors` is the connected set — the one answer
    /// the Profiles page and the pick both take (#1530).
    public func isConnectedMonitorSet(_ monitors: [String]) -> Bool {
        !monitors.isEmpty
            && MonitorSet(monitors: monitors).matches(liveFingerprints)
    }

    /// Whether a profile other than `name` holds `monitors` — a
    /// save of `name` then leaves the set with its owner (#1530).
    public func isOwnedElsewhere(
        _ monitors: [String],
        than name: String
    ) -> Bool {
        profiles.allProfiles().contains {
            $0.name != name && $0.set(matching: monitors) != nil
        }
    }

    /// Strips the connected set from every other profile of its
    /// count when `profile` holds it — `saveProfile`'s tail.
    func claimLiveSet(heldBy profile: Profile) throws -> [String] {
        let live = liveFingerprints
        guard !live.isEmpty, profile.set(matching: live) != nil
        else { return [] }
        return try profiles.claim(live, for: profile.name)
    }

    /// Hands `monitors` to `profile` — the load's and the pick's
    /// one hand-over. A set the profile does not hold yet arrives
    /// in the order its current owner stored, else in the live
    /// order, and carries no pins: the profile's own numbered pins
    /// reach it (#3647).
    private func handOver(
        _ monitors: [String],
        to profile: inout Profile
    ) throws -> [String] {
        if profile.set(matching: monitors) == nil {
            let held = heldSet(matching: monitors)
            profile.upsert(
                held
                    ?? (isConnectedMonitorSet(monitors)
                        ? liveMonitorSet : MonitorSet(monitors: monitors))
            )
            try profiles.write(profile)
        }
        return try profiles.claim(monitors, for: profile.name)
    }

    /// Loads `name` explicitly — `load_profile`, KiwiHub's Profile
    /// line —
    /// and, where its screen count fits, hands it the connected
    /// set first, so the load sticks at the next monitor change. A
    /// profile for another count loads dirty, claiming nothing
    /// (#36). Returns the profiles that lost the set.
    @discardableResult
    public func loadProfile(named name: String) throws -> [String] {
        // Ahead of the hand-over, which stores the live order.
        clearSessionScreenOrder()
        var profile = try profiles.read(name: name)
        let live = liveFingerprints
        var released: [String] = []
        let chosenHere = !live.isEmpty && profile.knows(count: live.count)
        if chosenHere {
            released = try handOver(live, to: &profile)
        }
        // Explicit user load: the profile's spaces become
        // authoritative — stale spaces are pruned and their
        // windows forwarded (see `pruneSpaces`).
        apply(
            profile: profile,
            cause: .explicit
        )
        // Last used with this many screens, only where it was
        // chosen with them.
        if chosenHere { recordLastUsed(named: name, count: live.count) }
        return released
    }

    /// Gives `monitors` to `name` — the Profiles page's pick,
    /// taken from its previous owner without a warning (ruled).
    /// Returns the profiles that lost it.
    ///
    /// No apply runs, so where the pick is the CONNECTED set the
    /// live profile's #36 fit is re-judged here: it fits exactly
    /// when it is the claimant (profiles.md ▸ "Let the apply judge
    /// the #36 fit" — a caller whose verdict differs says why), and
    /// then adopts the set's pins as the monitor-change exact arm
    /// does, or its next save would overwrite them with live's.
    @discardableResult
    public func claimMonitorSet(
        _ monitors: [String],
        for name: String
    ) throws -> [String] {
        var profile = try profiles.read(name: name)
        guard profile.knows(count: monitors.count) else {
            throw ProfileSaveError.screenCountMismatch(
                expected: profile.screenCounts,
                live: monitors.count
            )
        }
        if isConnectedMonitorSet(monitors) { clearSessionScreenOrder() }
        let released = try handOver(monitors, to: &profile)
        recordLastUsed(named: name, count: monitors.count)
        if isConnectedMonitorSet(monitors),
            let current = profiles.currentName
        {
            if current == name {
                spacePins = keepingPins(
                    of: Set(liveTemporarySpaces),
                    over: runtimePins(of: profile)
                )
                resolveSpaceDisplays()
                retile()
                emitSpaceChange()
                profiles.markClean()
            } else if released.contains(current) {
                profiles.markDirty()
            }
        }
        return released
    }

    /// The New Screen Setup window's Use (#3648): stores the
    /// connected setup under `name` in `order` — the numbers the
    /// window showed — takes it from any other holder and records it
    /// last used. A profile not live loads as `load_profile` does;
    /// the live one takes the setup in place, as the Profiles page's
    /// pick does, so its temporary Spaces and unsaved changes stay.
    /// Where `alwaysUse`, it becomes this Mac's default for the
    /// count. Returns the profiles that lost the setup.
    @discardableResult
    public func useForNewScreens(
        named name: String,
        order: ScreenOrder,
        alwaysUse: Bool
    ) throws -> [String] {
        try checkNewScreensOrder(order)
        var profile = try profiles.read(name: name)
        let live = liveFingerprints
        guard profile.knows(count: live.count) else {
            throw ProfileSaveError.screenCountMismatch(
                expected: profile.screenCounts,
                live: live.count
            )
        }
        profile.upsert(
            MonitorSet(monitors: order.fingerprints),
            reordering: true
        )
        try profiles.write(profile)
        let released: [String]
        if profiles.currentName == name {
            refitLiveScreenOrder()
            released = try claimMonitorSet(live, for: name)
        } else {
            released = try loadProfile(named: name)
        }
        if alwaysUse {
            try profiles.setDefault(name: name, count: live.count)
        }
        return released
    }

    /// The sets `name` could take: every set a profile holds of a
    /// screen count it knows, plus the connected one where it fits,
    /// minus its own — the connected one first, then by owner.
    public func claimableMonitorSets(
        for name: String
    ) -> [ClaimableMonitorSet] {
        guard let profile = try? profiles.read(name: name)
        else { return [] }
        let own = Set(profile.monitorSets.map(\.sortedKey))
        return profile.screenCounts.sorted()
            .flatMap { monitorSets(count: $0) }
            .filter {
                !own.contains(MonitorSet(monitors: $0.monitors).sortedKey)
            }
    }

    /// Every set a profile saved for `count` screens holds, plus
    /// the connected one where it has that count, each with its
    /// holder — the connected one first, then by owner. What a
    /// Desktop binding can be scoped to (#1609), and the pool a
    /// profile's claimable sets are drawn from (#1530).
    public func monitorSets(count: Int) -> [ClaimableMonitorSet] {
        let peers = profiles.allProfiles().filter {
            $0.knows(count: count)
        }
        var sets = Set(
            peers.flatMap { $0.sets(count: count).map(\.sortedKey) }
        )
        let live = MonitorSet(monitors: liveFingerprints).sortedKey
        if !live.isEmpty, live.count == count { sets.insert(live) }
        return
            sets
            .map { monitors in
                ClaimableMonitorSet(
                    monitors: monitors,
                    owner: peers.first {
                        $0.set(matching: monitors) != nil
                    }?.name,
                    isConnected: isConnectedMonitorSet(monitors)
                )
            }
            .sorted {
                if $0.isConnected != $1.isConnected {
                    return $0.isConnected
                }
                return ($0.owner ?? "", $0.monitors.joined())
                    < ($1.owner ?? "", $1.monitors.joined())
            }
    }

    /// The one-time settle of sets several profiles held before
    /// #1530 — each stays with the profile that loads it today.
    /// Called at the format crossing (`loadConfig`) and after a
    /// restore, whose files may predate the rule; never per boot.
    func settleSharedSets() {
        do {
            for line in try profiles.settleSharedSets() {
                onLog(line)
            }
        } catch {
            onLog("profiles: settling shared monitor sets failed: \(error)")
        }
    }

    /// The `save_profile` / `load_profile` answer: plain `ok`, or
    /// the profiles that lost the connected set and why, so a
    /// scripted save is not a silent change to another file.
    /// English — a machine contract (core-boundaries.md).
    static func claimResponse(
        _ released: [String],
        claimant: String
    ) -> CommandResponse {
        guard !released.isEmpty else { return .ok() }
        return .ok(
            .object([
                "taken_from": .array(released.map { .string($0) }),
                "reason": .string(
                    "The connected screen setup now belongs to "
                        + "'\(claimant)'; a screen setup belongs to "
                        + "one profile."
                ),
            ])
        )
    }
}
