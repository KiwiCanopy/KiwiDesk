import Foundation

extension RaiseHandBack {
    /// The app in front as the anchor took the focus, ahead of any
    /// sequence for it: an app switched to in between is in front by
    /// the time a sequence begins, and a slow one has not reported.
    struct AnchorFront {
        var anchor: WindowID
        let front: pid_t?
        let at: Date
    }

    /// Follows a native-tab re-key.
    func rekey(old: WindowID, new: WindowID) {
        if newerKey?.window == old { newerKey?.window = new }
        if activation?.anchor == old { activation?.anchor = new }
        if baseline?.anchor == old { baseline?.anchor = new }
        if outrun?.anchor == old { outrun?.anchor = new }
        if anchorFront?.anchor == old { anchorFront?.anchor = new }
    }
}

/// The app in front as a commanded focus lands, read ahead of the
/// raise it schedules: a ⌘Tab in that ~70 ms gap, to an app slow to
/// report its window, is in front by the time the sequence begins
/// (#3859).
extension KiwiCore {
    /// A focus command: the key goes to `id`, from the app in front
    /// now. A repeat for the same window reads the front again.
    func noteCommandedFocus(_ id: WindowID, leaving: WindowID?) {
        // A report of the OS state this command supersedes may
        // still be in its read's flight (#1088). A same-target
        // command — the z-order closing re-asserts — supersedes
        // nothing, so a click landing inside that flight stands.
        if (leaving ?? activeSpace?.focused) != id {
            eventLoop.lastCommandedFocus = .now
        }
        raiseHandBack.newerKey = nil
        noteAnchorFront(id)
    }

    func noteAnchorFront(_ id: WindowID) {
        raiseHandBack.anchorFront = .init(
            anchor: id,
            front: frontmostPIDProvider?(),
            at: wallClock()
        )
    }

    func freshActivation(now: Date) -> RaiseHandBack.Activation? {
        raiseHandBack.activation.flatMap {
            now.timeIntervalSince($0.at) < Self.selfRaiseEchoWindow
                ? $0 : nil
        }
    }

    func freshAnchorFront(of anchor: WindowID)
        -> RaiseHandBack.AnchorFront?
    {
        guard let noted = raiseHandBack.anchorFront,
            noted.anchor == anchor,
            wallClock().timeIntervalSince(noted.at)
                < Self.selfRaiseEchoWindow
        else { return nil }
        return noted
    }

    /// Whether `front` was not in front as the sequence began, or as
    /// `anchor` took the focus. An app KiwiDesk was still bringing
    /// forward for an earlier focus can land after the reading.
    func cameForward(_ front: pid_t, over anchor: WindowID)
        -> Bool
    {
        if let before = raiseHandBack.baseline?.front,
            !owns(front: front, pid: before)
        {
            return true
        }
        guard let noted = freshAnchorFront(of: anchor),
            let before = noted.front,
            !owns(front: front, pid: before),
            // With its last window gone macOS picks the next app.
            state.windows.all.contains(where: {
                owns(front: before, pid: $0.pid)
            })
        else { return false }
        // Judged as of the reading: a raise live then can land after
        // its own echo window has closed.
        return !raisedAhead(
            front,
            of: noted.at,
            now: noted.at,
            sparing: anchor
        )
    }
}
