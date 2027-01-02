import AppKit
import KiwiDeskCore

/// Closing: back to the desk, or on to a pick.
extension SpaceOverviewController {
    /// Esc, the shortcut, or the keyboard lost: fades out.
    func close() {
        guard let opening else { return }
        let still = opening.model.still || !opening.isDrawn
        let views = opening.views
        end(distrusting: false)
        leave(views, after: 0, over: still ? 0 : 0.15)
    }

    /// Sleep, a locked screen, a changed screen: nothing fades.
    func closeAtOnce() {
        guard let opening else { return }
        let views = opening.views
        end(distrusting: false)
        leave(views, after: 0, over: 0)
        clearLeaving()
    }

    /// Goes to the pick under the picture, which then grows into it.
    func pick(_ pick: SpaceOverviewModel.Pick) {
        guard let opening else { return }
        let model = opening.model
        if let lineup = pick.lineup,
            let block = core.overviewLineupBlock(lineup)
        {
            model.refusal = DesktopsText.lineupReason(block)
            NSSound.beep()
            return changed()
        }
        guard Self.stands(pick, model.doors.overview()) else {
            model.onDeadKey()
            return model.reload()
        }
        let selection = pick.selection
        let space = model.selectedSpace
        let window = selection.window.flatMap { space?.window($0) }
        let own = ProcessInfo.processInfo.processIdentifier
        let column = model.column(of: selection.display)
        let index = column?.index(of: selection.space)
        let grows = canGrow(into: window, index, of: column)
        let views = opening.views
        end(
            distrusting: window.map {
                PanelHandBack.distrustsHandoff(
                    pick: $0.info.pid,
                    own: own
                )
            } ?? false
        )
        core.withoutSpaceTransition {
            go(to: pick, lastFocused: space?.line.lastFocused)
        }
        guard grows, let column, let index else {
            let still = model.still
            return leave(views, after: 0, over: still ? 0 : 0.15)
        }
        column.zoomed = index
        column.zoom.target = 1
        model.ground.go(to: 0, over: 0.25)
        model.chrome.go(to: 0, over: 0.06)
        grow(model, views)
    }

    /// Whether the desk still has what the picture offered.
    static func stands(
        _ pick: SpaceOverviewModel.Pick,
        _ now: DesktopOverview
    ) -> Bool {
        let space = pick.selection.space
        let line = now.screens.flatMap(\.spaces).first { $0.space == space }
        guard let line else { return false }
        if let window = pick.selection.window,
            !line.windows.contains(where: { $0.id == window })
        {
            return false
        }
        guard let lineup = pick.lineup else { return true }
        return now.lineups.first { $0.name == lineup }?.spaces
            .contains(space) == true
    }

    /// The camera needs the Space on its screen and its pictures: a
    /// panel growing to the screen would read as a flash.
    private func canGrow(
        into window: SpaceOverviewSpace.Window?,
        _ index: Int?,
        of column: SpaceOverviewColumn?
    ) -> Bool {
        guard let opening, opening.art.mode == .pictures,
            !opening.model.still, let column, let index,
            opening.art.wallpapers[column.display] != nil,
            column.geometry.inView(at: column.offset.x).contains(index)
        else { return false }
        if case .fullScreen = window?.place { return false }
        let id = window?.id
        return id == nil || id.flatMap { opening.art.pictures[$0] } != nil
    }

    private func go(
        to pick: SpaceOverviewModel.Pick,
        lastFocused: WindowID?
    ) {
        let selection = pick.selection
        if let lineup = pick.lineup {
            core.overviewShow(lineup: lineup, landingOn: selection.space)
            guard let window = selection.window, window != lastFocused
            else { return }
            core.jump(to: .window(window))
        } else if let window = selection.window {
            core.jump(to: .window(window))
        } else {
            core.overviewJump(to: selection.space, lastFocused: lastFocused)
        }
    }

    /// Lets go of the opening: the pictures first, then the keys, all
    /// panels still standing.
    private func end(distrusting: Bool) {
        guard let opening else { return }
        opening.pictures?.want([])
        actWatch.end()
        opening.model.end()
        self.opening = nil
        number += 1
        owesRead = false
        owesLateRead = false
        clock?.invalidate()
        clock = nil
        if let sink = opening.sink { core.bus.removeSink(sink) }
        if let token = opening.fontSet {
            NotificationCenter.default.removeObserver(token)
        }
        leaving = opening.panels
        let keys = opening.keys
        keys.delegate = nil
        handBack.release(distrusting: distrusting) { keys.orderOut(nil) }
    }

    /// Fades `views` out, then takes their panels away, held for a
    /// click's second press (#3209).
    private func leave(
        _ views: [SpaceOverviewView],
        after wait: TimeInterval,
        over seconds: TimeInterval
    ) {
        let hold = leaving.map(clickHold).max() ?? 0
        let current = number
        after(wait) { [weak self] in
            guard let self, number == current else { return }
            for view in views { fade(view, to: 0, over: seconds) }
            after(seconds) { [weak self] in
                guard let self, number == current else { return }
                let rest = hold - wait - seconds
                guard rest > 0 else { return clearLeaving() }
                for panel in leaving {
                    panel.contentView = nil
                    panel.backgroundColor = .black
                    panel.alphaValue = PanelPresence.holdAlpha
                }
                after(rest) { [weak self] in
                    guard self?.number == current else { return }
                    self?.clearLeaving()
                }
            }
        }
    }

    /// The picked Space grows to its place on the screen, then goes.
    private func grow(
        _ model: SpaceOverviewModel,
        _ views: [SpaceOverviewView]
    ) {
        let screen = core.screen(for: views[0].column.display)
        guard let screen else { return leave(views, after: 0, over: 0) }
        clock = DisplayLinkDriver(screen: screen) { [weak self] dt in
            _ = model.step(min(dt, 0.05))
            for view in views { view.draw() }
            if self?.leaving.isEmpty != false { self?.clock?.stop() }
        }
        clock?.start()
        leave(views, after: Self.growth, over: 0.08)
    }

    /// How long the picked Space grows; its windows land meanwhile.
    static let growth: TimeInterval = 0.3

    func clearLeaving() {
        for panel in leaving {
            panel.orderOut(nil)
            panel.contentView = nil
        }
        leaving = []
        if opening == nil {
            clock?.invalidate()
            clock = nil
        }
    }
}
