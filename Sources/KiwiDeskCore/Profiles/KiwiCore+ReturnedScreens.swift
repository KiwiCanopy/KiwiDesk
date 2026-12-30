import Foundation

/// Screens back whose Desktops' memory is not shown yet (#3860).
/// While it stands, macOS is rearranging the Desktops and no reading
/// is a swipe.
struct ReturnedScreens: Equatable {
    /// SkyLight display UUIDs.
    var uuids: Set<String>
    /// What each area showed before the first of them came back
    /// (#4423).
    var shown: [PlacementID: SpaceID]
    var at: ContinuousClock.Instant = .now
    var wallAt: Date
}

/// On replug, the Space the user is in stays the one shown, on
/// whichever screen it lands on (#3860) — the mirror of
/// `KiwiCore+UnplugFocus.swift`. macOS sends the Desktop change about
/// half a second AHEAD of the display report, and may send more than
/// one, so from the first sign of a returning screen until its
/// report is settled the switch handler picks no Space. The settle,
/// which places the Spaces, then shows what the returned screens
/// remember.
extension KiwiCore {
    /// How long a screen a reading names may stay unreported before
    /// its readings count as swipes again.
    nonisolated static let returnBound: Duration = .seconds(5)

    /// Opens the debt for a screen `snapshot` names that no display
    /// report has. The switch handler's alone, ahead of the verdict.
    func noteReturning(in snapshot: DesktopSnapshot) {
        guard desktopMemory.settledSpaces != snapshot.currentSpaces
        else { return }
        let unreported = unreportedScreens(in: snapshot)
        let owed = desktopMemory.returnedScreens?.uuids ?? []
        if !unreported.isSubset(of: owed) { oweReturnedScreens(unreported) }
    }

    /// Whether `snapshot` is macOS rearranging the Desktops around a
    /// returning screen rather than a switch: a screen is still owed
    /// its memory, or the reading repeats the one the screen change
    /// filed.
    func desktopsRearranged(in snapshot: DesktopSnapshot) -> Bool {
        if desktopMemory.settledSpaces == snapshot.currentSpaces {
            return true
        }
        guard let owed = desktopMemory.returnedScreens else { return false }
        return monitorSettlePending
            || owed.at.duration(to: .now) < Self.returnBound
    }

    /// The screens `snapshot` names that no display report has. None
    /// in shared mode, whose one managed display is no screen's.
    private func unreportedScreens(
        in snapshot: DesktopSnapshot
    ) -> Set<String> {
        let connected = Set((desktopMemory.connectedScreens ?? [:]).values)
        guard !connected.isDisjoint(with: desktopMemory.filedSpaces.keys)
        else { return [] }
        return Set(snapshot.currentSpaces.keys).subtracting(connected)
    }

    private func oweReturnedScreens(_ uuids: Set<String>) {
        // One no report answered is an older return's.
        var owed =
            desktopMemory.returnedScreens.flatMap {
                $0.at.duration(to: .now) < Self.returnBound ? $0 : nil
            }
            ?? ReturnedScreens(
                uuids: [],
                shown: state.workspaces.shownByPlacement,
                wallAt: wallClock()
            )
        owed.uuids.formUnion(uuids)
        desktopMemory.returnedScreens = owed
    }

    /// Ahead of a display report's fold: each screen it drops files
    /// what it shows under the Desktop it was on, and each one it
    /// brings is owed that memory. The Desktops left shown are filed
    /// here, so a swipe ahead of the settle leaves one of them. The
    /// departed windows are noted for the change (#4451), and the
    /// UUIDs of the screens connected are kept here, since macOS names
    /// no gone screen's. Returns whether the set of screens changed;
    /// never at the first report.
    func noteScreens(for event: KiwiEvent) -> Bool {
        guard case .displaysChanged(let displays) = event else { return false }
        var now: [DisplayID: String] = [:]
        for display in displays {
            now[display.id] = desktopMemory.readDisplayUUID(display.id)
        }
        let prior = desktopMemory.connectedScreens
        desktopMemory.connectedScreens = now
        guard let prior, Set(prior.values) != Set(now.values)
        else { return false }
        let reading = desktopMemory.readDesktops()
        let left = prior.filter { !now.values.contains($0.value) }
        state.noteScreenChange(
            left: Set(left.keys),
            arrived: Set(
                now.filter { !prior.values.contains($0.value) }.keys
            )
        )
        if !left.isEmpty {
            rememberSharedDeparture(from: Set(prior.values), in: reading)
        }
        for (display, uuid) in left {
            // One still owed its memory shows the resolve's defaults.
            guard desktopMemory.returnedScreens?.uuids.contains(uuid) != true,
                let desktop = departedDesktop(of: uuid, in: reading)
            else { continue }
            rememberLeaving(display, leaving: desktop)
        }
        let arrived = Set(now.values).subtracting(prior.values)
        if !arrived.isEmpty { oweReturnedScreens(arrived) }
        onLog("screens changed: Desktops \(reading.currentSpaces)")
        fileSettledDesktops(reading)
        return true
    }

    /// Reads where the screen changes since the last settle left each
    /// departed window (#4451). At the settle alone: at the report a
    /// parked window still lies where the returned screen now is, and
    /// macOS moves it after.
    func settleScreenChanges() {
        var read: [String] = []
        state.settleScreenChange { id in
            let screen = windowServer.readWindowBounds(id)
                .flatMap(desktopMemory.readScreen)
            let name = screen.map { "\($0.raw)" } ?? "none"
            read.append("w\(id.raw) on \(name)")
            return screen
        }
        guard !read.isEmpty else { return }
        onLog(
            "screens settled: away "
                + read.sorted().joined(separator: ", ")
        )
    }

    /// A window leaving while a returned screen is owed its memory
    /// left ahead of the retile that takes it home: its Space went
    /// with the report, so it is noted as one away through it (#4451).
    /// Not a move verb's own departure, plain or followed, which goes
    /// by its screen.
    func noteReturningDeparture(of id: WindowID) {
        guard let owed = desktopMemory.returnedScreens,
            !desktopMoveDeparting(id, now: wallClock()),
            eventLoop.eagerDepartureInFlight?.window != id
        else { return }
        state.noteScreenChange(
            of: id,
            left: [],
            arrived: Set(owed.uuids.compactMap(display(forUUID:)))
        )
    }

    /// A shared Desktop files every screen at once, so nothing is
    /// filed while one of the screens `connected` until now is owed
    /// its memory. A Desktop with no stamp yet is `reading`'s own only
    /// where that is the one last filed, not one just switched to.
    private func rememberSharedDeparture(
        from connected: Set<String>,
        in reading: DesktopSnapshot
    ) {
        let owed = desktopMemory.returnedScreens?.uuids ?? []
        guard owed.isDisjoint(with: connected),
            let key = sharedDesktopKey(in: reading),
            let desktop = departedDesktop(of: key, in: reading)
                ?? (desktopMemory.filedSpaces[key]
                    == reading.currentSpaces[key]
                    ? reading.currentKey(on: key) : nil)
        else { return }
        rememberSharedScreens(leaving: desktop)
    }

    /// The Desktop a gone screen showed, by its stamp alone: the
    /// unplug renumbers the rest. A first visit's stamp is confirmed
    /// by a later reading, so `reading` answers for it.
    private func departedDesktop(
        of uuid: String,
        in reading: DesktopSnapshot
    ) -> DesktopKey? {
        if let filed = desktopMemory.shownDesktops[uuid] { return filed }
        guard let native = desktopMemory.filedSpaces[uuid],
            let key = reading.key(of: native),
            key.isIdentity
        else { return nil }
        return key
    }

    /// Runs a screen change's profile choice, then pays the debt. The
    /// Desktops are read ahead of the choice, so a swipe landing
    /// during it differs from what is filed and stays a switch.
    func settlingReturns(
        if screensChanged: Bool = true,
        _ choice: () -> Void
    ) {
        guard screensChanged else { return choice() }
        let returned = takeReturnedScreens()
        // Unstamped: the choice mints, and a second stamped reading
        // this close would judge a write still landing (#1147).
        let reading = desktopMemory.readDesktops()
        choice()
        fileSettledDesktops(reading)
        showReturnedScreens(returned, in: reading)
    }

    /// Ends the debt: the returned screens now connected, or none
    /// after a press or a commanded focus since, which chose what the
    /// screens show. Taken ahead of the profile choice, whose own
    /// apply may focus.
    private func takeReturnedScreens() -> ReturnedScreens? {
        guard var owed = desktopMemory.returnedScreens else { return nil }
        desktopMemory.returnedScreens = nil
        guard
            !leftPress(since: owed.wallAt),
            !eventLoop.focusCommanded(since: owed.at)
        else { return nil }
        owed.uuids.formIntersection(displaysByUUID().keys)
        return owed.uuids.isEmpty ? nil : owed
    }

    /// Shows what each returned screen's Desktop remembers, save in
    /// the area holding the active Space. A Desktop with no memory
    /// leaves the screen as the resolve placed it: the first-visit
    /// pick avoids every Space shown, the user's own first.
    private func showReturnedScreens(
        _ returned: ReturnedScreens?,
        in reading: DesktopSnapshot
    ) {
        guard let returned else { return }
        let active = state.workspaces.activeSpace
            .flatMap { state.workspaces.placement(of: $0) }
        if let shared = sharedDesktopKey(in: reading) {
            if let desktop = reading.currentKey(on: shared) {
                showSharedReturn(returned, arriving: desktop, except: active)
            }
            return
        }
        for uuid in returned.uuids.sorted() {
            guard let display = display(forUUID: uuid),
                let desktop = reading.currentKey(on: uuid)
            else { continue }
            if active?.display != display,
                let native = reading.currentSpaces[uuid],
                let cursor = rememberedVirtualSpace(of: native, in: reading),
                state.workspaces.spaces(on: display).contains(cursor)
            {
                showArriving(cursor, on: display, as: desktop, in: reading)
            } else if desktopMemory.areaSpaces[desktop] != nil {
                showAreaSpaces(
                    on: display,
                    arriving: desktop,
                    in: reading,
                    except: active
                )
            }
        }
    }

    /// The Desktops a screen change left shown: filed at its report
    /// and again at its settle, never by a profile apply, which may
    /// run inside the switch handler (#888). With them a late Desktop
    /// notification repeating them moves nothing and the next swipe is
    /// judged against them, not the arrangement before.
    /// Moves `lastDesktopSpace` with `lastDesktop`, so a Desktop
    /// settle pending at a report that changes the main screen's
    /// Desktop stands down whole; the screen change's own retile
    /// draws (`docs/design-decisions.md`, #3860).
    func fileSettledDesktops(_ reading: DesktopSnapshot) {
        guard !reading.currentSpaces.isEmpty else { return }
        desktopMemory.settledSpaces = reading.currentSpaces
        desktopMemory.shownDesktops = reading.currentDesktops
        lastDesktop = reading.mainCurrentKey
        desktopMemory.lastDesktopSpace = reading.mainCurrentSpace
    }
}
