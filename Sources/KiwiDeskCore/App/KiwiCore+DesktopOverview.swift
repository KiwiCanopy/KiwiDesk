import AppKit

/// KiwiHub's Desktops side (#1229): one reading of every screen, on
/// the macOS Desktop it shows (#4229). Its Spaces list their members
/// from state; a window in macOS full screen lists on its Space's
/// line wherever it is (#3486). The panel keeps a reading until
/// something it shows has moved.
extension KiwiCore {
    /// `area` is the area KiwiHub opened over: its screen's column
    /// and its area group are "here" (#3572). It settles the lineup
    /// first, since the trail picks `moveLineups`, so it may emit
    /// `lineup_change`; never call it from a view's body.
    public func desktopOverview(on area: PlacementID?) -> DesktopOverview {
        settleLineup()
        let snapshot = desktopMemory.readDesktops()
        let byUUID = displaysByUUID()
        let main = PositionalDisplays.liveMainID
        let displays = state.workspaces.allDisplays
        let positions = ScreenShiftPlan.namePositions(of: displays)
        let screens = Self.physicalOrder(displays)
            .map { screen in
                let grouping = overviewGrouping(on: screen.id, here: area)
                let held = heldDesktop(on: screen.id, in: snapshot)
                return DesktopOverview.Screen(
                    display: screen.id,
                    name: screen.name,
                    isMain: screen.id == main,
                    isHere: screen.id == area?.display,
                    isBehindFullScreen: held != nil,
                    spaces: overviewLines(
                        grouping.spaces,
                        uuid: byUUID.first { $0.value.id == screen.id }?.key,
                        held: held,
                        in: snapshot
                    ),
                    areas: grouping.areas,
                    position: positions[screen.id]
                )
            }
        return DesktopOverview(
            screens: screens,
            yours: jumpFocusedWindow(),
            lineups: overviewLineups,
            moveLineups: overviewMoveLineups,
            spaceParts: appWide.kiwiHubSpaceParts.shown
        )
    }

    /// Left to right, then top to bottom: System Settings ▸
    /// Displays' arrangement read as rows. AppKit's y grows UP, so
    /// the screen above has the larger `minY`.
    static func physicalOrder(_ displays: [Display]) -> [Display] {
        displays.sorted { lhs, rhs in
            if lhs.frame.minX != rhs.frame.minX {
                return lhs.frame.minX < rhs.frame.minX
            }
            if lhs.frame.minY != rhs.frame.minY {
                return lhs.frame.minY > rhs.frame.minY
            }
            return lhs.fingerprint < rhs.fingerprint
        }
    }

    /// A screen's `spaces`: each one's live members, then its away
    /// windows — those up on `held`, the Desktop behind a full-screen
    /// Space, in the rank they return in, and the screen's away
    /// full-screen ones (#3486) — and last what no Space holds.
    private func overviewLines(
        _ spaces: [SpaceID],
        uuid: String?,
        held: SkyLight.SpaceID?,
        in snapshot: DesktopSnapshot
    ) -> [DesktopOverview.SpaceLine] {
        let shared = sharedDesktops(in: snapshot)
        let fullScreen = fullScreenAway(
            on: uuid,
            in: snapshot,
            shared: shared
        )
        // Shown in any of the screen's areas (#3517).
        let shown = state.workspaces.visibleSpaces
        let lines = spaces.map { id in
            let waiting = awayMembers(of: id)
                .compactMap { state.awayWindows[$0] }
                .filter { $0.nativeSpace == held }
            return overviewLine(
                id,
                isShown: shown.contains(id),
                windows: liveMembers(of: id)
                    + awayWindows(waiting + fullScreen, in: id, snapshot),
                lastFocused: state.workspaces[id]
                    .flatMap(state.focusAnchor(of:))
            )
        }
        // Only what no screen's Space will take back: with shared
        // Desktops a window filed on another screen is listed there.
        let unfiled =
            state.awayWindows.values
            .filter { $0.isUp && $0.nativeSpace == held }
            .sorted { $0.id.raw < $1.id.raw }
            + fullScreen
        return lines
            + unfiledLine(
                unfiled.filter {
                    self.unfiled($0, outside: spaces, shared: shared)
                },
                snapshot
            )
    }

    /// A Space's live members as the overview lists them.
    private func liveMembers(of id: SpaceID) -> [DesktopOverview.Window] {
        let members = state.workspaces[id].map(state.effectiveMembers(of:))
        return (members ?? []).compactMap { member in
            state.windows[member].map(overviewWindow)
        }
    }

    private func overviewLine(
        _ id: SpaceID,
        isShown: Bool,
        windows: [DesktopOverview.Window],
        lastFocused: WindowID?
    ) -> DesktopOverview.SpaceLine {
        let marker: DesktopOverview.Marker? =
            switch spaceMarker(of: id) {
            case .held?: .held
            case .temporary?: .temporary
            case nil: nil
            }
        return DesktopOverview.SpaceLine(
            space: id,
            icon: configuredSpaceGlyph(of: id),
            mode: state.workspaces[id]?.mode,
            isShown: isShown,
            marker: marker,
            windows: windows,
            lastFocused: lastFocused
        )
    }

    private func overviewWindow(
        _ window: ManagedWindow
    ) -> DesktopOverview.Window {
        DesktopOverview.Window(
            id: window.id,
            pid: window.pid,
            app: window.appName,
            title: window.title,
            block: window.isFullscreen ? .fullScreen : nil
        )
    }
}
