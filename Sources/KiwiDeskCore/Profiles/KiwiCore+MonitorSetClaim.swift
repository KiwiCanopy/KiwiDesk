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

    /// Whether the screen `key` names — a pin, a held Space's
    /// origin: an area key — is connected (#4337).
    func isConnected(screenKey key: String) -> Bool {
        ScreenAreaKey.isConnected(key, among: liveFingerprints)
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

    /// Whether a Save of `profile` writes the connected set as its
    /// own: it holds the set, or no other profile does.
    func holdsLiveSet(_ profile: Profile) -> Bool {
        profile.set(matching: liveFingerprints) != nil
            || !isOwnedElsewhere(liveFingerprints, than: profile.name)
    }

    /// Whether a Save of `profile` stores the connected setup, pins
    /// included.
    func storesLiveSetup(_ profile: Profile) -> Bool {
        holdsLiveSet(profile)
            || !profile.knows(count: liveFingerprints.count)
    }

    /// Whether a Save of the live profile keeps a new Space's pin
    /// (#4152). Reads the profile files, so never ask it in a body.
    public var liveSaveStoresPins: Bool {
        guard let name = profiles.currentName,
            let profile = try? profiles.read(name: name)
        else { return true }
        return storesLiveSetup(profile)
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
    /// reach it (#3647). A pick admitting a count has stored the set
    /// already (`admitCount`, #3768).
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

    /// `handOver` of the connected set, ending the session's renumber
    /// ahead of it, since it stores the live order. An error that is
    /// no landed claim puts the renumber back (#4089).
    private func handOverConnected(
        _ monitors: [String],
        to profile: inout Profile
    ) throws -> Result<[String], ProfileClaimFailed> {
        let session = profiles.screenOrders
        clearSessionScreenOrder()
        do {
            return try landing { try handOver(monitors, to: &profile) }
        } catch {
            profiles.screenOrders = session
            throw error
        }
    }

    /// Loads `name` explicitly — `load_profile`, KiwiHub's Profile
    /// line —
    /// and, where its screen count fits, hands it the connected
    /// set first, so the load sticks at the next monitor change. A
    /// profile for another count loads dirty, claiming nothing
    /// (#36). Returns the profiles that lost the set. A thrown
    /// `ProfileClaimFailed` means the profile itself loaded; any
    /// other error changed nothing (#4089).
    @discardableResult
    public func loadProfile(named name: String) throws -> [String] {
        var profile = try profiles.read(name: name)
        let live = liveFingerprints
        var claim: Result<[String], ProfileClaimFailed> = .success([])
        let chosenHere = !live.isEmpty && profile.knows(count: live.count)
        if chosenHere {
            claim = try handOverConnected(live, to: &profile)
        } else {
            clearSessionScreenOrder()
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
        return try claim.get()
    }

    /// Gives `monitors` to `name` — the Profiles page's pick,
    /// taken from its previous owner without a warning (ruled).
    /// A set of a count `name` does not know gives it that count,
    /// with the arrangement the New Screen Setup window would
    /// suggest (#3768). Returns the profiles that lost it; a thrown
    /// `ProfileClaimFailed` means `name` took it (#4089).
    ///
    /// No apply runs, so where the pick is the CONNECTED set the
    /// live profile's #36 fit is re-judged here: it fits exactly
    /// when it is the claimant (profiles-adoption.md ▸ "Let the apply judge
    /// the #36 fit" — a caller whose verdict differs says why), and
    /// then adopts the set's pins as the monitor-change exact arm
    /// does, or its next save would overwrite them with live's.
    @discardableResult
    public func claimMonitorSet(
        _ monitors: [String],
        for name: String
    ) throws -> [String] {
        var profile = try profiles.read(name: name)
        guard !monitors.isEmpty else {
            throw ProfileSaveError.screenCountMismatch(
                expected: profile.screenCounts,
                live: 0
            )
        }
        let connected = isConnectedMonitorSet(monitors)
        let admitting = !profile.knows(count: monitors.count)
        if admitting {
            try admitCount(of: monitors, connected: connected, to: &profile)
        }
        let claim =
            try connected
            ? handOverConnected(monitors, to: &profile)
            : landing { try handOver(monitors, to: &profile) }
        recordLastUsed(named: name, count: monitors.count)
        if connected, let current = profiles.currentName {
            if current == name {
                // The stored order may not be the fit's (#3768).
                if admitting { refitLiveScreenOrder() }
                spacePins = keepingPins(
                    of: Set(liveTemporarySpaces),
                    over: runtimePins(of: profile)
                )
                resolveSpaceDisplays()
                retile()
                emitSpaceChange()
                profiles.markClean()
            } else if claim.released.contains(current) {
                profiles.markDirty()
            }
        }
        return try claim.get()
    }

    /// Gives `profile` the count of `monitors`, which it does not
    /// know, with the suggestion `arrangement(of:in:)` answers in
    /// the order the set is shown in — the window's for the
    /// connected set, else the holder's (#3768). Read before the set
    /// lands: after it the count is known and has no pins.
    private func admitCount(
        of monitors: [String],
        connected: Bool,
        to profile: inout Profile
    ) throws {
        let held = heldSet(matching: monitors)
        let order =
            connected
            ? screenOrder(for: profile)
            : ScreenOrder(held?.monitors ?? monitors)
        let pins = arrangement(of: profile, in: order)
        profile.upsert(
            held ?? MonitorSet(monitors: order.fingerprints),
            arrangement: pins,
            shownIn: order
        )
        try profiles.write(profile)
    }

    /// Every set a profile saved for `count` screens holds, plus
    /// the connected one where it has that count, each with its
    /// holder — the connected one first, then by owner. What a
    /// Desktop binding can be scoped to (#1609), and the pool a
    /// profile's claimable sets are drawn from (#1530, #3768).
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

    /// A claiming verb's answer: plain `ok`, or the profiles that
    /// lost the set and why, so a
    /// scripted save is not a silent change to another file.
    /// English — a machine contract (core-boundaries.md).
    static func claimResponse(
        _ released: [String],
        claimant: String,
        connected: Bool = true
    ) -> CommandResponse {
        guard !released.isEmpty else { return .ok() }
        return .ok(
            .object([
                "taken_from": .array(released.map { .string($0) }),
                "reason": .string(
                    "The \(connected ? "connected " : "")screen setup "
                        + "now belongs to "
                        + "'\(claimant)'; a screen setup belongs to "
                        + "one profile."
                ),
            ])
        )
    }
}
