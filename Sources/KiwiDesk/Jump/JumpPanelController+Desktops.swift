import AppKit
import KiwiDeskCore

/// KiwiHub's Spaces side (#1229): which screen it reads from and
/// what a pick does. Moves go through Core's overview doors, which
/// cross no Desktop (#4233); Move here and Swap here ask Core at
/// the press, as the Windows side does
/// (gui-kiwihub.md ▸ A KiwiHub pick asks Core at the press).
extension JumpPanelController {
    func wireDesktops(_ model: JumpModel) {
        model.desktopsDoors.load = { [weak self] in
            guard let self else {
                return DesktopOverview(screens: [], yours: nil)
            }
            return self.core.desktopOverview(on: self.hubArea)
        }
        model.loadIcons = { Self.icons(for: $0) }
        model.desktopsDoors.act = { [weak self, weak model] action in
            guard let self, let model,
                let overview = model.desktops?.state.overview
            else { return }
            self.perform(action, in: overview, model: model)
        }
        // ⌘, opens Profiles, whose Desktops card binds them.
        model.desktopsDoors.openSettings = { [weak self] in
            guard let self, self.dismiss(distrusting: false) else { return }
            self.core.barMenuHooks.openSettings(.profiles)
        }
        watchDesktops()
    }

    /// Refuses in the panel what Core refuses at the press; else
    /// runs the pick. A plain drop keeps KiwiHub open on the target
    /// line and shows a window that did not move (#3165), and so does
    /// a follow whose own window stays; every other pick closes it
    /// first and names one after the close.
    func perform(
        _ action: DesktopsAction,
        in overview: DesktopOverview,
        model: JumpModel
    ) {
        if let refusal = refusal(of: action, in: overview) {
            // The strip offered one that changed since (#4229).
            if action.namesLineup { model.refreshDesktops() }
            model.refuseDesktops(refusal)
            return
        }
        if case .addLineup(let name) = action {
            // KiwiHub stays open on the lineup under its new name.
            switch core.addLineupToProfile(name) {
            case .success(let kept):
                model.reloadDesktops(selecting: kept)
                model.onAnnounce(model.desktopsSpoken)
            case .failure(let refusal):
                model.refuseDesktops(DesktopsText.addRefusal(refusal))
            }
            return
        }
        if case .drop(let ids, let target, let follow) = action,
            case let stays = follow ? followFailure(ids, to: target) : nil,
            !follow || stays != nil
        {
            // Asked once: a reason that lifts meanwhile must not let
            // the follow switch under the open panel.
            let failed =
                [stays].compactMap { $0 }
                + move(
                    stays == nil ? ids : Array(ids.dropFirst()),
                    to: target,
                    follow: false
                )
            model.reloadDesktops(selecting: target)
            if let words = Self.words(failed, in: overview) {
                model.refuseDesktops(words)
            } else {
                model.onAnnounce(model.desktopsSpoken)
            }
            return
        }
        let own = ProcessInfo.processInfo.processIdentifier
        let pid = landingPid(action, in: overview)
        guard
            dismiss(
                distrusting: pid.map {
                    PanelHandBack.distrustsHandoff(pick: $0, own: own)
                } ?? false
            )
        else { return }
        let failed = run(action, in: overview)
        // Spoken only: the refusal sound answers an in-panel
        // refusal alone (`JumpRefusalRowTests`).
        guard let words = Self.words(failed, in: overview) else { return }
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [.announcement: words, .priority: 90]
        )
    }

    /// What a move left behind says: Core's reason where it gave
    /// one, else that the window did not move.
    private static func words(
        _ failed: [Failure],
        in overview: DesktopOverview
    ) -> String? {
        let words = failed.compactMap { failure -> String? in
            if let reason = failure.reason {
                return DesktopsText.moveRefusal(reason)
            }
            return overview.window(failure.id).map(DesktopsText.notMoved)
        }
        // Windows refused for one reason say it once.
        var seen = Set<String>()
        let once = words.filter { seen.insert($0).inserted }
        return once.isEmpty ? nil : once.joined(separator: ". ")
    }

    /// `reason` in the panel's words; a lineup that stopped fitting
    /// under the open panel says why by name (#4472).
    private func words(
        _ reason: OverviewMoveRefusal,
        for target: DesktopsTarget
    ) -> String {
        guard reason == .noLineup, let lineup = target.lineup else {
            return DesktopsText.moveRefusal(reason)
        }
        return core.overviewLineupBlock(lineup)
            .map(DesktopsText.lineupReason)
            ?? DesktopsText.refusal(.notInLineup(target.space, lineup))
    }

    /// What Core refuses for `action` now, in the panel's words.
    private func refusal(
        of action: DesktopsAction,
        in overview: DesktopOverview
    ) -> String? {
        // The panel's area, as the pick below reads it.
        let hub = hubArea
        switch action {
        case .moveWindowHere(let id):
            return core.moveHereRefusal(.window(id), on: hub)
                .map(Self.words)
        case .swapWindowHere(let id):
            return core.swapRefusal(.window(id), on: hub)
                .map(Self.words)
        case .moveYours(let target, let follow):
            return overview.yours.flatMap {
                core.overviewMoveRefusal(
                    $0,
                    into: target.space,
                    follow: follow,
                    showing: target.lineup
                )
            }.map { words($0, for: target) }
        case .drop(let ids, let target, let follow):
            // A follow's window is asked before the switch, so its
            // refusal stays in the panel (#3171); more windows still
            // move beside it, unless the lineup went: that refuses
            // the whole drop (#4472).
            guard follow, let reason = followFailure(ids, to: target)?.reason,
                ids.count == 1 || reason == .noLineup
            else { return nil }
            return words(reason, for: target)
        case .showLineup(let name):
            return core.overviewLineupBlock(name)
                .map(DesktopsText.lineupReason)
        case .addLineup(let name):
            return core.lineupScopeRefusal(of: name)
                .map(DesktopsText.addRefusal)
        case .jump, .jumpWindow:
            return nil
        }
    }

    /// Why the window a Drop & follow would travel with stays.
    private func followFailure(
        _ ids: [WindowID],
        to target: DesktopsTarget
    ) -> Failure? {
        guard let first = ids.first,
            let reason = core.overviewMoveRefusal(
                first,
                into: target.space,
                follow: true,
                showing: target.lineup
            )
        else { return nil }
        return Failure(id: first, reason: reason)
    }

    /// The footer says why in a sentence where a row has room for the
    /// Desktop's name alone (#4233).
    private static func words(_ block: JumpMoveBlock) -> String {
        guard case .otherDesktop = block else {
            return JumpRowText.refusal(block)
        }
        return DesktopsText.moveRefusal(.onAnotherDesktop)
    }

    private static func words(_ block: JumpSwapBlock) -> String {
        guard case .otherDesktop = block else {
            return JumpRowText.refusal(block)
        }
        return DesktopsText.moveRefusal(.onAnotherDesktop)
    }

    /// The app a pick leaves in front, where one is known.
    private func landingPid(
        _ action: DesktopsAction,
        in overview: DesktopOverview
    ) -> pid_t? {
        switch action {
        case .jumpWindow(let id), .swapWindowHere(let id),
            .moveWindowHere(let id):
            return overview.window(id)?.pid
        case .jump(let target):
            return target.lastFocused.flatMap(overview.window)?.pid
        case .drop(let ids, _, follow: true):
            return ids.first.flatMap(overview.window)?.pid
        case .showLineup(let name):
            return core.overviewLandingPid(lineup: name)
        case .drop(_, _, follow: false), .moveYours, .addLineup:
            return nil
        }
    }

    /// A window a move left where it was, with Core's reason where
    /// it gave one.
    struct Failure {
        let id: WindowID
        let reason: OverviewMoveRefusal?
    }

    /// Runs `action`; the windows a move refused.
    private func run(
        _ action: DesktopsAction,
        in overview: DesktopOverview
    ) -> [Failure] {
        switch action {
        case .jump(let target):
            core.overviewJump(
                to: target.space,
                lastFocused: target.lastFocused
            )
        case .moveYours(let target, let follow):
            guard let yours = overview.yours else { return [] }
            return move([yours], to: target, follow: follow)
        case .showLineup(let name):
            core.overviewShow(lineup: name)
        // `perform` ran it, with the panel open.
        case .addLineup:
            break
        case .jumpWindow(let id):
            core.jump(to: .window(id))
        case .moveWindowHere(let id):
            _ = core.moveHere(.window(id), on: hubArea)
        case .swapWindowHere(let id):
            core.swapHere(.window(id), on: hubArea)
        case .drop(let ids, let target, let follow):
            return move(ids, to: target, follow: follow)
        }
        return []
    }

    /// One move per window in pick order; a follow goes last, on
    /// the first-picked window, so the others leave before the
    /// Space switches and focus lands on it. Each window is asked
    /// first: the verb would cue its refusal on the window, behind
    /// the panel.
    private func move(
        _ ids: [WindowID],
        to target: DesktopsTarget,
        follow: Bool
    ) -> [Failure] {
        guard let first = ids.first else { return [] }
        let rest = follow ? Array(ids.dropFirst()) : ids
        var failed = rest.compactMap { move($0, to: target, follow: false) }
        if follow, let failure = move(first, to: target, follow: true) {
            failed.insert(failure, at: 0)
        }
        return failed
    }

    private func move(
        _ id: WindowID,
        to target: DesktopsTarget,
        follow: Bool
    ) -> Failure? {
        // Only the follow shows the lineup; the others just move.
        let lineup = follow ? target.lineup : nil
        if let reason = core.overviewMoveRefusal(
            id,
            into: target.space,
            follow: follow,
            showing: lineup
        ) {
            return Failure(id: id, reason: reason)
        }
        let moved =
            if let lineup {
                core.overviewMove(id, into: target.space, showing: lineup)
            } else {
                core.overviewMove(id, into: target.space, follow: follow)
            }
        return moved ? nil : Failure(id: id, reason: nil)
    }
}
