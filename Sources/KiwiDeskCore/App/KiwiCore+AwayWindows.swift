import ApplicationServices

/// The away ledger's writers and readers (#1146):
/// `StateCoordinator.awayWindows`, beside the visible-only state.
/// An entry is written on a `vanished` the compositor confirmed or
/// a follow's verb named (#3052) and at the boot census, pruned by a
/// census that no longer hosts
/// the id (the corrective `closed`), and read by Open-or-Focus
/// `get_state` and a Desktop move — never the Space Bar, which draws the
/// Desktop in front of the user (#1228). The argument is
/// state-and-layout-away.md's.
extension KiwiCore {
    /// The cadence the ledger is re-read at while non-empty: a
    /// backstop while WindowServer's destroys reach
    /// `noteAwayDestroyed` (#2660), the whole job otherwise.
    static let awayCensusInterval: Duration = .seconds(5)
    static let awayBackstopInterval: Duration = .seconds(60)

    var awayCensusCadence: Duration {
        windowCreates.isLive && NativeSpaces.canReadWindowSpaces
            ? Self.awayBackstopInterval : Self.awayCensusInterval
    }

    /// A WindowServer destroy of an away window (#2660), or KiwiHub's
    /// ⌘W finding it on no Space (#3951), owes it a
    /// per-window check, run after the wake grace and never inside
    /// the event port's drain, which the border pump waits on.
    func noteAwayDestroyed(_ id: WindowID) {
        guard state.awayWindows[id] != nil else { return }
        onLog("away: w\(id.raw) reported gone")
        desktopMemory.awayDestroyed.insert(id)
        // The set gathers a burst; the check is never pushed later.
        guard !deferred.isScheduled(.awayDestroyCheck) else { return }
        deferred.schedule(
            .awayDestroyCheck,
            after: Self.wakeUpGrace
        ) { [weak self] in
            guard let self, self.eventLoop.isRunning else { return }
            self.pruneDestroyedAway()
        }
    }

    /// Owes a gone away window the check a WindowServer destroy does
    /// (#2660): where destroys go unheard, the census would leave its
    /// row up for 5 s. Never a prune here, which emits inside the
    /// panel's own settling.
    func oweAwayCheck(_ id: WindowID) {
        guard state.awayWindows[id] != nil,
            !desktopMemory.awayDestroyed.contains(id),
            desktopMemory.readWindowSpace(id) == .gone
        else { return }
        noteAwayDestroyed(id)
    }

    /// Prunes each reported away window the compositor hosts on
    /// no Space; one still hosted waits for the census.
    func pruneDestroyedAway() {
        let ids = desktopMemory.awayDestroyed
        desktopMemory.awayDestroyed = []
        for id in ids.sorted(by: { $0.raw < $1.raw }) {
            guard let entry = state.awayWindows[id] else { continue }
            let reading = desktopMemory.readWindowSpace(id)
            guard reading == .gone else {
                onLog(
                    "away: w\(id.raw) still \(reading), left to the census"
                )
                continue
            }
            pruneAwayWindow(entry)
        }
    }

    /// The element KiwiDesk kept of an away window, nil for one away
    /// since before KiwiDesk adopted it.
    func awayElement(of id: WindowID) -> AXUIElement? {
        eventLoop.awayElements.element(
            of: id,
            away: Set(state.awayWindows.keys)
        )
    }

    /// Files `id` as away, from the facts the fold erased.
    func recordAwayWindow(
        _ id: WindowID,
        removed: AppliedEffects.RemovedWindow?,
        nativeSpace: SkyLight.SpaceID
    ) {
        guard let removed, let pid = removed.pid,
            !removed.isTransientOverlay
        else { return }
        state.awayWindows[id] = AwayWindow(
            id: id,
            pid: pid,
            appName: removed.app ?? "",
            appBundleID: removed.bundleID,
            title: removed.title ?? "",
            nativeSpace: nativeSpace
        )
        paySizesLeft(by: id, seenOn: nativeSpace)  // #4236
        scheduleAwayCensus()
    }

    /// Re-reads the ledger against ONE census: an entry the
    /// WindowServer no longer hosts is a window closed while
    /// away — pruned, and reported `closed` the way its close
    /// would have been had the Desktop been shown. A no-op
    /// without a census (absent, never faked); returns whether
    /// one was read, which is what keeps the task armed.
    @discardableResult
    func refreshAwayWindows() -> Bool {
        guard !state.awayWindows.isEmpty else { return false }
        let spaces = desktopMemory.topology.allSpaces()
        guard let census = desktopMemory.readCensus(spaces) else {
            return false
        }
        fold(census, pruning: true)
        return true
    }

    /// Re-reads the ledger's hosts with no prune: a Desktop move's
    /// reap, which must not read a window mid-move as closed (#3034).
    func refreshAwayHosts() {
        guard !state.awayWindows.isEmpty,
            let census = desktopMemory.readCensus(
                desktopMemory.topology.allSpaces()
            )
        else { return }
        fold(census, pruning: false)
    }

    /// Folds ONE census into the ledger — the reading every
    /// consumer of the ledger then sees, so a keystroke and
    /// `get_state` never disagree about a window's Desktop or
    /// parking.
    /// `pruning: false` updates hosts and parking only: a prune
    /// emits a `window_destroyed` synchronously, which a command
    /// in flight must not do mid-dispatch (a Lua handler may
    /// `execute` back in) — the settle and the task prune.
    /// Nothing here redraws: no bar reads the ledger (#1228),
    /// and a prune's own `window_destroyed` is what a consumer
    /// hears.
    func fold(_ census: DesktopCensus, pruning: Bool) {
        for entry in state.awayWindows.values.sorted(by: {
            $0.id.raw < $1.id.raw
        }) {
            guard let host = census.hosts[entry.id] else {
                if pruning, !hostedOnFullScreen(entry, in: census) {
                    pruneAwayWindow(entry)
                }
                continue
            }
            state.awayWindows[entry.id]?.nativeSpace = host.space
            state.awayWindows[entry.id]?.isUp = host.isUp
            paySizesLeft(by: entry.id, seenOn: host.space)  // #4236
        }
    }

    /// Whether the compositor still hosts `entry` on one of the
    /// census's full-screen Spaces, which its `hosts` never lists
    /// (#2930): that absence is no close. Files the Space.
    private func hostedOnFullScreen(
        _ entry: AwayWindow,
        in census: DesktopCensus
    ) -> Bool {
        guard
            case .hosted(let space) = desktopMemory.readWindowSpace(
                entry.id
            ),
            census.fullScreen.contains(space)
        else { return false }
        state.awayWindows[entry.id]?.nativeSpace = space
        return true
    }

    /// Retires what still names a window that is gone for good:
    /// the #1207 focus memory and every arrival debt — a debt to
    /// a window that can never arrive would hold the settle's
    /// refocus down for nothing.
    func retireAwayDebts(of id: WindowID) {
        retireDesktopFocus(of: id)
        state.focusRecency[id] = nil
        desktopMemory.returnFocus.retire(id)
        followFocus.retire(id)
        jump.retire(id)
        forgetBspSplits(of: id)  // #3672
    }

    private func pruneAwayWindow(_ entry: AwayWindow) {
        let space = state.rememberedSpace(of: entry.id)
        state.forgetGoneForGood(entry.id)
        retireAwayDebts(of: entry.id)
        paySizesLeft(by: entry.id, seenOn: nil)
        if let space {
            endEmptySizes(
                SizeCheck(space: space, desktop: entry.nativeSpace)
            )
        }
        onLog(
            "away: w\(entry.id.raw) (\(entry.appName)) closed "
                + "while its Desktop was away"
        )
        emitWindowDestroyed(
            entry.id,
            app: entry.appName,
            bundleID: entry.appBundleID,
            space: space,
            reason: .closed
        )
    }

    /// Arms the periodic re-read; self-re-arming while the
    /// ledger is non-empty AND the last read answered, so an
    /// empty ledger costs nothing and a failed read does not
    /// poll — the next vanish, boot seed or Desktop settle
    /// re-arms it.
    func scheduleAwayCensus() {
        guard !state.awayWindows.isEmpty else { return }
        deferred.schedule(
            .awayCensus,
            after: awayCensusCadence
        ) { [weak self] in
            guard let self, self.eventLoop.isRunning else { return }
            if self.refreshAwayWindows() {
                self.scheduleAwayCensus()
            }
        }
    }

    /// The boot census (#1146): every layer-0 window of an
    /// observed app that sits UP on a Desktop nobody shows joins
    /// the ledger, filed under the session snapshot's space
    /// where the id is in it (`.restored`, #1010), else the
    /// Desktop's remembered Space, else UNFILED — known to the
    /// classifier and Open-or-Focus, filed at its reveal. A carried
    /// filing it finds up there, observed app or not, resumes as
    /// the departure it was (`resumeCarriedDeparture`, #2907).
    ///
    /// **A PARKED window is not seeded (#1234)**, which applies
    /// at boot the rule the runtime already applies: every
    /// consumer requires `isUp` — `awayMembers(of:)` filters on
    /// it and the reach re-reads it from its own census — so a
    /// parked entry can serve nobody, and "minimized while away
    /// is not reachable" is #1146's own ruled residue. It could
    /// only ever LEAK: nothing tracks such a window, so no
    /// return ends its entry, and the compositor still hosts it,
    /// so no prune does either. Six immortal entries on the dev
    /// machine kept the 5 s census armed for the life of the
    /// process (the probe is on the issue).
    func seedAwayWindows() {
        let spaces = desktopMemory.topology.allSpaces()
        guard let census = desktopMemory.readCensus(spaces) else { return }
        let refs = Dictionary(
            eventLoop.liveApps().map { ($0.pid, $0.ref) },
            uniquingKeysWith: { first, _ in first }
        )
        var seeded = 0
        for (id, host) in census.hosts.sorted(by: {
            $0.key.raw < $1.key.raw
        }) {
            guard census.isAway(id), admitBootAway(id, host, refs: refs)
            else { continue }
            // A pocketed window is in no Space (#4233).
            if state.rememberedSpace(of: id) == nil,
                !state.isPocketed(id),
                let key = NativeSpaces.key(of: host.space, in: spaces),
                let space = desktopMemory.virtualSpaces[key],
                state.workspaces[space] != nil
            {
                state.remember(id, in: space)
            }
            seeded += 1
        }
        let fullScreen = seedFullScreenAway(census, refs: refs)
        if seeded > 0 {
            onLog("boot census: \(seeded) window(s) on away Desktops")
        }
        if seeded + fullScreen > 0 { scheduleAwayCensus() }
    }

    /// The away members of `space`, in the order the row would
    /// come back (#1207's rank); unfiled and parked entries
    /// excluded — a window minimized while away is not reached,
    /// as one minimized here is not.
    func awayMembers(of space: SpaceID) -> [WindowID] {
        state.awayWindows.values
            .filter { $0.isUp && state.rememberedSpace(of: $0.id) == space }
            .map(\.id)
            .sorted(by: state.slotOrder)
    }

    /// An app's away windows, spaces in canonical order and by
    /// rank inside each; parked and unfiled entries last, by id.
    /// `app` is its `AppRef.listKey` (#3211) — a bundle id
    /// arrives lowercased, the command's normalization.
    func awayWindows(app: String) -> [AwayWindow] {
        let entries = state.awayWindows.values.filter {
            AppRef(bundleID: $0.appBundleID, name: $0.appName).listKey
                == app
        }
        guard !entries.isEmpty else { return [] }
        var ordered: [AwayWindow] = []
        for space in state.workspaces.allSpaces {
            for id in awayMembers(of: space.id) {
                if let entry = state.awayWindows[id],
                    entries.contains(entry)
                {
                    ordered.append(entry)
                }
            }
        }
        let filed = Set(ordered.map(\.id))
        ordered +=
            entries
            .filter { !filed.contains($0.id) }
            .sorted { $0.id.raw < $1.id.raw }
        return ordered
    }
}

extension KiwiCore {
    /// `base` with the space's away members inserted by the rank
    /// they will return in — the fold's own insert
    /// (`Space.insert(_:rank:ranks:)`), so the Open-or-Focus ring
    /// walks the row as the return will rebuild it. NOT for a bar
    /// derivation: the bar draws the Desktop in front of the user
    /// (#1228).
    func withAwayMembers(
        _ base: [WindowID],
        of space: SpaceID
    ) -> [WindowID] {
        let away = awayMembers(of: space)
        guard !away.isEmpty else { return base }
        var members = base
        for id in away where !members.contains(id) {
            guard let rank = state.departedSlots[id]?.rank else {
                members.append(id)
                continue
            }
            members.insert(
                id,
                at: Space.rankedInsertionIndex(
                    rank: rank,
                    in: members,
                    ranks: state.departedRanks
                )
            )
        }
        return members
    }
}
