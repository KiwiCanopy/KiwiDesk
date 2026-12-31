import Foundation

/// `move_here <bundle id> [text]` (#1513 ▸ Ruling): ONE window of
/// an app — its most recently focused open window not already in
/// the Space the user is on, a minimized one only once none is left
/// — moved here and focused through Jump to window's `moveHere(_:)`
/// (#1875). Each press takes the next, so repeats walk the app's
/// windows. `text` narrows to titles containing it. A window on a
/// Desktop no screen shows stays there, and the app is not opened
/// for it (#4233). An extra window, open or minimized, never counts
/// (#4525). `gather` is the all-windows verb (#1510).
extension KiwiCore {
    /// What `move_here` resolved to.
    enum MoveHerePick: Equatable {
        case window(WindowID)
        /// No matching window can move here — each is in native
        /// full screen; Move here cues why.
        case unmovable(WindowID)
        /// Each matching window left outside this Space is on a
        /// Desktop no screen shows (#4233).
        case otherDesktop
        /// Every matching window is already in this Space.
        case allHere
        /// The app has windows, and none matches the text.
        case noMatch(text: String)
        /// The app has no window KiwiDesk knows, or extra ones alone.
        case noWindow
    }

    func moveHereCommand(_ args: [JSONValue]) -> CommandResponse {
        guard let bundleID = args.first?.stringValue?.lowercased()
        else { return .fail("expected app bundle id") }
        let text = args.dropFirst().first?.stringValue
            .flatMap { $0.isEmpty ? nil : $0 }
        guard let active = state.workspaces.activeSpace else {
            return .fail("no active Space to move into")
        }
        let pick = moveHerePick(bundleID: bundleID, into: active, text: text)
        // A hidden app's windows are not in state (#913).
        if pick == .noWindow || pick == .otherDesktop,
            let pid = openOrFocus.runningAppPID(bundleID),
            eventLoop.appIsHidden(pid)
        {
            moveHiddenApp(pid, into: active, matching: text)
            return .ok()
        }
        switch pick {
        case .window(let id), .unmovable(let id):
            onLog("move_here: \(bundleID) — w\(id.raw)")
            return moveHere(.window(id))
                ? .ok() : .fail("could not move the \(bundleID) window here")
        case .otherDesktop:
            cueMoveHere(.cannotMoveHereOtherDesktop)
            return .fail("the \(bundleID) window is on another Desktop")
        case .allHere:
            cueMoveHere(.allHere(app: appName(bundleID)))
            return .fail("every \(bundleID) window is already here")
        case .noMatch(let text):
            cueMoveHere(.noTitleMatch(app: appName(bundleID), text: text))
            return .fail("no \(bundleID) window matches \(text)")
        case .noWindow:
            if let text {
                cueMoveHere(
                    .noTitleMatch(app: appName(bundleID), text: text)
                )
                return .fail("no \(bundleID) window matches \(text)")
            }
            return launch([.string(bundleID)], newInstance: false)
        }
    }

    /// The pick, by `JumpTier`: open windows, in ring order, before
    /// minimized ones, each by recency, and only those on a Desktop
    /// some screen shows. A window already drawn in `active` counts
    /// as here — a sticky window the gate holds is always drawn
    /// here, so the gate refuses no candidate. Where none can move,
    /// a full-screen window is picked so Move here cues why, then
    /// another Desktop is named, ahead of "all here".
    func moveHerePick(
        bundleID: String,
        into active: SpaceID,
        text: String?
    ) -> MoveHerePick {
        let ring = cycleRing(bundleID: bundleID, away: [])
        let known = jump.knownWindows()
        let minimized = state.minimizeOrder.reversed()
            .filter { record in
                record.bundleID?.lowercased() == bundleID
                    && !record.isExtra  // as the ring's (#4525)
                    && (known.map { $0.contains(record.id) } ?? true)
            }.map(\.id)
        let elsewhere =
            windowsElsewhere(bundleID: bundleID)
            + minimized.filter(windowIsAway)
        let desktops = desktopMemory.readDesktops()
        let awayFullScreen = openAwayWindows(app: bundleID)
            .filter { awayIsFullScreen($0, in: desktops) }.map(\.id)
        guard
            !(ring + minimized + elsewhere + awayFullScreen).isEmpty
        else { return .noWindow }
        let matching: (WindowID) -> Bool = { [self] id in
            text.map { Self.titleMatches(knownTitle(id), $0) } ?? true
        }
        let open = ring.filter(matching)
        let outside = open.filter { !isDrawnHere($0, active) }
        let movable = outside.filter {
            !isFullScreen($0) && !windowIsAway($0)
        }
        let parked = minimized.filter { matching($0) && !windowIsAway($0) }
        let pid =
            openOrFocus.runningAppPID(bundleID)
            ?? ring.first.flatMap { state.windows[$0]?.pid }
        if let id = mostRecentWindow(of: movable, pid: pid)
            ?? mostRecentWindow(of: parked, pid: pid)
        {
            return .window(id)
        }
        let fullScreen =
            outside.filter(isFullScreen) + awayFullScreen.filter(matching)
        if let id = mostRecentWindow(of: fullScreen, pid: pid) {
            return .unmovable(id)
        }
        if elsewhere.contains(where: matching) { return .otherDesktop }
        if !open.isEmpty { return .allHere }
        // Reached only with a text: without one every window
        // matches, and the guard above leaves a window to pick.
        return .noMatch(text: text ?? "")
    }

    private func knownTitle(_ id: WindowID) -> String {
        state.windows[id]?.title ?? state.awayWindows[id]?.title
            ?? minimizedRecord(id)?.title ?? ""
    }

    /// Whether `title` contains `text`, case-, accent- and
    /// width-insensitive — a title changes, so never an exact match.
    static func titleMatches(_ title: String, _ text: String) -> Bool {
        title.range(
            of: text,
            options: [
                .caseInsensitive, .diacriticInsensitive,
                .widthInsensitive,
            ]
        ) != nil
    }

    private func isFullScreen(_ id: WindowID) -> Bool {
        state.windows[id]?.isFullscreen == true
    }

    /// In `active` already, or a sticky window rendering there.
    private func isDrawnHere(_ id: WindowID, _ active: SpaceID) -> Bool {
        guard let window = state.windows[id] else { return false }
        return state.workspaces.space(of: id) == active
            || state.stickyRenderSpace(of: window) == active
    }

    private func appName(_ bundleID: String) -> String {
        state.windows.all.first {
            $0.appBundleID?.lowercased() == bundleID
        }?.appName
            ?? state.minimizeOrder.first {
                $0.bundleID?.lowercased() == bundleID
            }?.app ?? bundleID
    }

    private func cueMoveHere(_ refusal: WindowActionRefusal) {
        cueOnFocusedWindow(refusal, verb: "move_here")
    }
}
