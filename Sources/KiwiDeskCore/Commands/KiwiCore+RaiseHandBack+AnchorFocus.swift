import Foundation

extension RaiseHandBack {
    /// When the anchor took the focus, ahead of any sequence for it:
    /// an app the user switches to after that moment is theirs, even
    /// where it is in front by the time a sequence begins (#3859).
    struct AnchorFocus {
        var anchor: WindowID
        let at: Date
    }

    /// Follows a native-tab re-key.
    func rekey(old: WindowID, new: WindowID) {
        if newerKey?.window == old { newerKey?.window = new }
        if activation?.anchor == old { activation?.anchor = new }
        if baseline?.anchor == old { baseline?.anchor = new }
        if outrun?.anchor == old { outrun?.anchor = new }
        if anchorFocus?.anchor == old { anchorFocus?.anchor = new }
    }
}

/// The moment a focus lands, which a user's press after it outranks
/// (#3859 ▸ Ruling): an app their key press or click brought forward
/// since is their switch, and one that came forward with no press is
/// KiwiDesk's or an app's own.
extension KiwiCore {
    /// A focus command: the key goes to `id` now. A repeat for the
    /// same window restarts the moment; a sequence's closing
    /// re-assert (`reasserting`) keeps a fresh one, being no new focus.
    func noteCommandedFocus(
        _ id: WindowID,
        leaving: WindowID?,
        reasserting: Bool = false
    ) {
        // A report of the OS state this command supersedes may
        // still be in its read's flight (#1088). A same-target
        // command — the z-order closing re-asserts — supersedes
        // nothing, so a click landing inside that flight stands.
        if (leaving ?? activeSpace?.focused) != id {
            eventLoop.lastCommandedFocus = .now
        }
        if reasserting, freshAnchorFocus(of: id) != nil { return }
        noteAnchorFocus(id)
    }

    /// Records the moment and opens the key stamp gate for it, so a
    /// ⌘Tab after a focus no placement accompanied is stamped too.
    func noteAnchorFocus(_ id: WindowID) {
        raiseHandBack.anchorFocus = .init(anchor: id, at: wallClock())
        holdKeyStampGate()
    }

    /// How long the anchor's moment can still decide, nil once over.
    func anchorFocusLiveFor() -> TimeInterval? {
        guard let noted = raiseHandBack.anchorFocus else { return nil }
        let left =
            Self.selfRaiseEchoWindow
            - wallClock().timeIntervalSince(noted.at)
        return left > 0 ? left : nil
    }

    func freshActivation(now: Date) -> RaiseHandBack.Activation? {
        raiseHandBack.activation.flatMap {
            now.timeIntervalSince($0.at) < Self.selfRaiseEchoWindow
                ? $0 : nil
        }
    }

    func freshAnchorFocus(of anchor: WindowID)
        -> RaiseHandBack.AnchorFocus?
    {
        guard let noted = raiseHandBack.anchorFocus,
            noted.anchor == anchor,
            wallClock().timeIntervalSince(noted.at)
                < Self.selfRaiseEchoWindow
        else { return nil }
        return noted
    }

    /// Whether `front` was not in front as the sequence began, or a
    /// user's press had brought it forward by then, after `anchor`
    /// took the focus. Read at the start, so a long sequence cannot
    /// outlast the moment.
    func cameForward(_ front: pid_t, over anchor: WindowID) -> Bool {
        guard let baseline = raiseHandBack.baseline else { return false }
        if let before = baseline.front, !owns(front: front, pid: before) {
            return true
        }
        guard baseline.anchor == anchor, let pressed = baseline.pressed
        else { return false }
        return owns(front: front, pid: pressed)
    }

    /// The app a key press or click after `anchor`'s focus brought
    /// forward, nil for none. The press that moved the focus is older
    /// than the focus, so it never counts.
    func pressedForward(since anchor: WindowID?) -> pid_t? {
        guard let anchor, let noted = freshAnchorFocus(of: anchor)
        else { return nil }
        return pressedForward(after: noted.at)
    }

    /// The app a key press or click after `moment` brought forward,
    /// nil for none: the one reading of "the user pressed since"
    /// over the `PressedActivation` pick. A press at or before the
    /// moment is the one that caused it, so it never counts.
    func pressedForward(after moment: Date) -> pid_t? {
        guard let picked = pressedActivation.pick(now: wallClock()),
            picked.at > moment
        else { return nil }
        return picked.pid
    }
}
