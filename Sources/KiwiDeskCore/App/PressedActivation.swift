import Foundation

/// The app a user's press brought forward: a left press (#3905) —
/// a click on its Dock icon, or on one of its windows or panels —
/// or a key press (#3914), ⌘Tab, a launcher's Return, a KiwiDesk
/// shortcut's fire (#3919). A placement
/// bounce (#1161) is an app taking the focus with no input, so a
/// focus report from the app the user's press activated is their
/// pick, never a bounce. A press is bound to the FIRST app that
/// comes forward within its grace, once, so an app grabbing the
/// focus after it is still bounced. The raise hand-back (#3859) and
/// the switch and move settles (#3913) read the same pick through
/// `pressedForward(after:)`: an app pressed to after their moment
/// keeps the front. Every reader is
/// state-and-layout-focus-distrust.md's and
/// state-and-layout-focus-handover.md's.
@MainActor
struct PressedActivation {
    /// A pick: the app the press activated and the press time.
    struct Pick {
        let pid: pid_t
        let at: Date
        /// A key press, which counts only where it came after the
        /// placement it would excuse (`placementBounce`).
        let byKey: Bool
    }

    /// Longest gap between a key press and the activation it
    /// caused: a ⌘Tab's Tab press measured 0.08–0.21 s before its
    /// activation (#3914), Spotlight's Return 0.35 s (#1599).
    static let keyGrace: TimeInterval = 0.5

    /// The last key press, nil for none — the keybinding manager's
    /// stamp, which the keyboard tap and a fired binding write,
    /// wired at boot (`KeyPressStampWiringTests`); unwired, no key
    /// was pressed.
    var lastKeyPress: @MainActor () -> KeyPressStamp.Reading? = {
        nil
    }

    /// A press no activation has claimed yet.
    private var press: Date?
    /// The stamp of the last key press an activation has spent.
    private var spentKey: TimeInterval?
    /// The app the last bound press activated.
    private var picked: Pick?

    /// Notes a left press at `at`. A press one of KiwiDesk's bars
    /// absorbed is none: its own command takes the focus there,
    /// and an app it did not activate must not claim it.
    mutating func notePress(at: Date, absorbed: Bool) {
        press = absorbed ? nil : at
    }

    /// Binds the waiting press to `pid`, the app that came forward
    /// at `now`, where the press is no older than its grace. Either
    /// way the press is spent: the first activation after a press
    /// is the one it caused. A left press outranks a key press.
    mutating func noteActivation(of pid: pid_t, now: Date) {
        let key = freshKeyPress(now: now)
        if let at = press {
            press = nil
            if now.timeIntervalSince(at) <= LaunchFollowIntent.pressGrace {
                picked = Pick(pid: pid, at: at, byKey: false)
                return
            }
        }
        guard let key, now.timeIntervalSince(key) <= Self.keyGrace
        else { return }
        picked = Pick(pid: pid, at: key, byKey: true)
    }

    /// The last key press, where no activation has spent it yet;
    /// spends it.
    private mutating func freshKeyPress(now: Date) -> Date? {
        guard let key = lastKeyPress(), key.at != spentKey else {
            return nil
        }
        spentKey = key.at
        return now.addingTimeInterval(-key.age)
    }

    /// Whether a stamped key was pressed after `moment`, whatever it
    /// brought forward (#3932); spends nothing.
    func keyPressed(after moment: Date, now: Date) -> Bool {
        guard let key = lastKeyPress() else { return false }
        return now.addingTimeInterval(-key.age) > moment
    }

    /// The press's pick, while `now` is inside the placement echo
    /// window after that press: a report of its app there answers
    /// the press, not a placement. Its pid is the one the
    /// activation announced, which may be a sibling process of the
    /// window's own (#1785), so a reader compares it through
    /// `EventLoop.names(_:appOf:)`.
    func pick(now: Date) -> Pick? {
        guard let picked,
            now.timeIntervalSince(picked.at) < PlacementLedger.echoWindow
        else { return nil }
        return picked
    }
}
