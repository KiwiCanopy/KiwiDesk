import Foundation
import KiwiDeskCore

/// KiwiHub's ⌘Q, ⌘H and ⌘W under way (#3951): the presses waiting
/// for their app, and what had not gone after `patience`. KiwiDesk
/// cannot tell a save question from a slow quit, so it says only that
/// the app is still there, and never forces one.
struct JumpActs: Equatable {
    struct Press: Equatable {
        let act: JumpAct
        let target: JumpActTarget
        /// The app's name.
        let app: String
        /// Uptime seconds past which it counts as still there.
        var deadline: TimeInterval
        /// How often this was asked: the second time the footer names
        /// the stronger step.
        var times = 1

        func isSame(_ other: Press) -> Bool {
            guard act == other.act else { return false }
            if target == other.target { return true }
            // A quit asks the app, whichever of its rows was pressed.
            return act == .quit && target.pid != nil
                && target.pid == other.target.pid
        }
    }

    /// The acts' clock in uptime seconds, a seam over the host read.
    @MainActor static var uptime: () -> TimeInterval = {
        ProcessInfo.processInfo.systemUptime
    }

    /// How long an app has before its row says it is still there.
    static let patience: TimeInterval = 2

    private(set) var pending: [Press] = []
    private(set) var stuck: [Press] = []
    /// The stuck press the footer names until the next input.
    var notice: Press?
    /// Why the last press was refused, shown on the revealed row.
    var refusal: JumpActBlock?

    /// A landing whose re-read a carry on Desktops put off.
    var owesRead = false

    /// How long after a landing a lost keyboard is still its doing:
    /// KiwiDesk's own focus comes a beat after the window is gone.
    static let afterbeat: TimeInterval = 0.5

    private var lastLanding: TimeInterval?

    /// How often a lost keyboard may still be taken back, two a
    /// press: macOS's next app and KiwiDesk's own focus each cost it
    /// once, and a further loss is the user going elsewhere.
    private var keyTakes = 0
    private(set) var tookKeys = false

    /// Whether a keyboard lost now is a press's doing, to be taken
    /// back; each yes spends one. `ended` tells a slow quit's process
    /// is gone, which costs the keys before the watch files it.
    mutating func takesKeys(
        at now: TimeInterval,
        ended: (Press) -> Bool
    ) -> Bool {
        guard keyTakes > 0,
            isUnderWay(at: now)
                || stuck.contains(where: { $0.act == .quit && ended($0) })
        else { return false }
        keyTakes -= 1
        tookKeys = true
        return true
    }

    private func isUnderWay(at now: TimeInterval) -> Bool {
        !pending.isEmpty
            || lastLanding.map { now - $0 < Self.afterbeat } ?? false
    }

    var isIdle: Bool { pending.isEmpty && stuck.isEmpty && !owesRead }

    mutating func ask(_ press: Press) {
        var press = press
        // Presses under way together each bring their own two.
        let asked = press.deadline - Self.patience
        keyTakes = (isUnderWay(at: asked) ? keyTakes : 0) + 2
        if let before = stuck.first(where: press.isSame) {
            press.times = before.times + 1
        }
        pending.removeAll(where: press.isSame)
        pending.append(press)
    }

    mutating func drop(_ act: JumpAct, _ target: JumpActTarget) {
        pending.removeAll { $0.act == act && $0.target == target }
    }

    /// Files each press by whether it `landed`; the ones that now
    /// count as still there, and whether anything landed.
    mutating func settle(
        at now: TimeInterval,
        landed: (Press) -> Bool
    ) -> (late: [Press], landed: Bool) {
        let before = pending.count + stuck.count
        pending.removeAll(where: landed)
        stuck.removeAll(where: landed)
        let gone = pending.count + stuck.count < before
        if gone { lastLanding = now }
        let late = pending.filter { $0.deadline <= now }
        pending.removeAll { $0.deadline <= now }
        // A hide asks nothing: one that did not land is dropped.
        let staying = late.filter { $0.act != .hide }
        for press in staying {
            stuck.removeAll(where: press.isSame)
            stuck.append(press)
        }
        if let shown = notice, !stuck.contains(shown) { notice = nil }
        return (staying, gone || late.count > staying.count)
    }

    /// The stuck press a window or app row of `target` shows.
    func stuck(on target: JumpActTarget) -> Press? {
        stuck.first {
            $0.target == target
                || ($0.act == .quit && $0.target.pid != nil
                    && $0.target.pid == target.pid)
        }
    }
}

/// What ⌘Q, ⌘H and ⌘W ask of Core, wired by the controller; a
/// test's acts on nothing.
@MainActor
struct JumpActDoors {
    /// Core's refusal, asked at the press.
    var refusal: (JumpAct, JumpActTarget) -> JumpActBlock? = { _, _ in nil }
    /// Runs the act; the closure hears a window with no close button.
    var run:
        (JumpAct, JumpActTarget, @escaping @MainActor () -> Void) -> Void =
            { _, _, _ in }
    var landed: (JumpAct, JumpActTarget) -> Bool = { _, _ in true }
    /// Reads the Windows list now.
    var loadList: () -> (JumpSnapshot, [JumpAppCandidate])? = { nil }
}
