import Foundation

/// Screens a Desktop reading names for the first time since they
/// were connected, and when: macOS rearranged the Desktops, nobody
/// swiped. Paid once their Spaces are placed (#3860).
struct ReturnedScreens: Equatable {
    /// SkyLight display UUIDs.
    var uuids: Set<String>
    var at: ContinuousClock.Instant
    var wallAt: Date
}

/// On replug, the Space the user is in stays the one shown, on
/// whichever screen it lands on (#3860) — the mirror of
/// `KiwiCore+UnplugFocus.swift`. macOS sends the Desktop change about
/// half a second AHEAD of the display report, so the handler runs
/// while every Space still lays out on the screens that were there:
/// it picks no Space, and the settle that places the Spaces pays what
/// the returned screens' other areas remember.
extension KiwiCore {
    /// The Desktop reading that first names a connected screen. The
    /// display report's own pass judges the profile, a binding's
    /// included; one already done has nothing left to wait for.
    func handleReturnedScreens(
        _ uuids: [String],
        in snapshot: DesktopSnapshot
    ) {
        var owed =
            desktopMemory.returnedScreens
            ?? ReturnedScreens(uuids: [], at: .now, wallAt: wallClock())
        owed.uuids.formUnion(uuids)
        desktopMemory.returnedScreens = owed
        let known = displaysByUUID()
        if !monitorSettlePending, uuids.allSatisfy({ known[$0] != nil }) {
            showReturnedScreens(takeReturnedScreens(), in: snapshot)
            tiler.motionGate.exemptingSwitch {
                retile(animated: false, pass: .reissue)
            }
        }
        updateBars()
    }

    /// The returned screens now connected, taken off the debt; one
    /// not reported yet stays owed. None after a press or a commanded
    /// focus since, which chose what the screens show.
    func takeReturnedScreens() -> Set<String> {
        guard var owed = desktopMemory.returnedScreens else { return [] }
        let ready = owed.uuids.intersection(displaysByUUID().keys)
        owed.uuids.subtract(ready)
        desktopMemory.returnedScreens = owed.uuids.isEmpty ? nil : owed
        guard
            !leftPress(since: owed.wallAt),
            !eventLoop.focusCommanded(since: owed.at)
        else { return [] }
        return ready
    }

    /// Shows what each returned screen's Desktop remembers, save in
    /// the area holding the active Space. A Desktop with no memory
    /// leaves the screen as the resolve placed it: the first-visit
    /// pick avoids every Space shown, the user's own first.
    func showReturnedScreens(
        _ uuids: Set<String>,
        in snapshot: DesktopSnapshot? = nil
    ) {
        guard !uuids.isEmpty else { return }
        let reading = snapshot ?? desktopMemory.readDesktops()
        let active = state.workspaces.activeSpace
            .flatMap { state.workspaces.placement(of: $0) }
        for uuid in uuids.sorted() {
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

    /// Ahead of a display report's fold: each screen it drops files
    /// what its areas show under the Desktop it was on, for the
    /// return, and leaves the filed reading, so the reading that names
    /// it again reads as a return and no swipe.
    func fileDepartingScreens(for event: KiwiEvent) {
        guard case .displaysChanged(let displays) = event else { return }
        let staying = Set(displays.map(\.id))
        let leaving = displaysByUUID().filter {
            !staying.contains($0.value.id)
        }
        guard !leaving.isEmpty else { return }
        let split = leaving.filter {
            state.workspaces.placements(of: $0.value.id).count > 1
        }
        if !split.isEmpty {
            let reading = desktopMemory.readDesktops()
            for (uuid, display) in split {
                guard let left = desktopMemory.shownSpaces[uuid],
                    let desktop = reading.key(of: left)
                else { continue }
                rememberAreaSpaces(on: display.id, leaving: desktop)
            }
        }
        for uuid in leaving.keys { desktopMemory.forgetScreen(uuid) }
    }
}
