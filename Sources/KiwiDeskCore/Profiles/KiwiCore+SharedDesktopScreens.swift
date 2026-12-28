import Foundation

/// A shared Desktop's memory per screen (#4423): with "Displays have
/// separate Spaces" off one Desktop covers every screen, so a switch
/// files what each screen's areas show under the Desktop left and
/// shows them again on its return. The Desktop's cursor
/// (`virtualSpaces`) stays the main screen's; the areas of every
/// screen, the main one included, are filed by slot in `areaSpaces`.
/// Gated on `sharedDesktopKey(in:)` alone.
extension KiwiCore {
    /// Files what every connected screen shows, in one write: the
    /// entry holds every screen's slots. Another screen count's slots
    /// stay for its return. A lone unsplit screen has the cursor and
    /// files nothing.
    func rememberSharedScreens(leaving desktop: DesktopKey) {
        let areas = connectedAreas
        guard areas.count > 1 else { return }
        let order = liveScreenOrder
        var shown = (desktopMemory.areaSpaces[desktop] ?? [:])
            .filter { !order.holds(raw: $0.key) }
        for area in areas {
            guard let space = state.workspaces.activeSpace(on: area.id),
                let slot = areaSlot(area, shared: true)
            else { continue }
            shown[slot.description] = space
        }
        desktopMemory.areaSpaces[desktop] = shown
        desktopMemory.spaceMemoryEstablished = true
    }

    /// Shows every screen but the main one, which the switch already
    /// moved, on what it showed on the arriving Desktop. A Desktop
    /// never visited gives each a free Space; one visited with nothing
    /// filed for a screen leaves it, since that Desktop's windows may
    /// sit in what it shows.
    func showSharedScreens(
        arriving desktop: DesktopKey,
        in snapshot: DesktopSnapshot
    ) {
        guard sharedDesktopKey(in: snapshot) != nil else { return }
        let main = display(forUUID: snapshot.mainUUID)
        let visited =
            desktopMemory.virtualSpaces[desktop] != nil
            || desktopMemory.areaSpaces[desktop] != nil
        var taken = spacesShownElsewhere(excluding: desktop, in: snapshot)
        for area in connectedAreas where area.display != main {
            guard
                let target = filedSpace(
                    for: desktop,
                    in: area,
                    shared: true
                ) ?? (visited ? nil : freeSpace(in: area, taken: taken))
            else { continue }
            taken.insert(target)
            state.workspaces.show(target, on: area.id)
        }
    }

    /// Shows a returned screen's areas on what the shared Desktop
    /// filed for them, save the one holding the active Space; an area
    /// with nothing filed keeps what the resolve placed (#3860).
    func showSharedReturn(
        on display: DisplayID,
        arriving desktop: DesktopKey,
        except active: PlacementID?
    ) {
        for area in state.workspaces.placements(of: display)
        where area.id != active {
            guard
                let filed = filedSpace(
                    for: desktop,
                    in: area,
                    shared: true
                )
            else { continue }
            state.workspaces.show(filed, on: area.id)
        }
    }

    /// The Space the shared `desktop` filed for the screen `display`,
    /// where it still lays out there: what a screen that became the
    /// main one shows, since the cursor names the former main's.
    func filedSharedSpace(
        for desktop: DesktopKey,
        on display: DisplayID
    ) -> SpaceID? {
        state.workspaces.placements(of: display).lazy.compactMap {
            self.filedSpace(for: desktop, in: $0, shared: true)
        }.first
    }

    /// The slots a shared Desktop files now. One left by a former
    /// split under separate Spaces, which refile no whole screen, is
    /// not in use, so a caller asks for them in shared mode alone.
    var connectedAreaSlots: Set<String> {
        Set(
            connectedAreas.compactMap {
                areaSlot($0, shared: true)?.description
            }
        )
    }

    /// The stored slot of `area`. A shared Desktop files every screen
    /// in one entry, so identical screens go by their own number;
    /// separate Spaces keep a Desktop per screen and the lower one.
    func areaSlot(_ area: Placement, shared: Bool) -> ScreenSlotKey? {
        guard shared else { return liveScreenOrder.slot(of: area.key) }
        return screenNumber(of: area.display).flatMap {
            liveScreenOrder.key(number: $0, areaID: area.key.areaID)
        }
    }

    /// Every connected screen's areas, screen by screen.
    private var connectedAreas: [Placement] {
        state.workspaces.allDisplays.flatMap {
            state.workspaces.placements(of: $0.id)
        }
    }
}
