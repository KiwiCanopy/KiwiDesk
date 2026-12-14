import Foundation

/// The app in front as a commanded focus lands, read ahead of the
/// raise it schedules: a ⌘Tab in that ~70 ms gap, to an app slow to
/// report its window, is in front by the time the sequence begins
/// (#3859).
extension KiwiCore {
    /// A focus command: the key goes to `id`, from the app in front
    /// now. A repeat for the same window reads the front again.
    func noteCommandedFocus(_ id: WindowID) {
        raiseHandBack.newerKey = nil
        noteAnchorFront(id)
    }

    func noteAnchorFront(_ id: WindowID) {
        let now = wallClock()
        var ours = Set(
            selfRaiseStamps.keys
                .filter { $0 != id && freshSelfRaise($0, now: now) }
                .compactMap { state.windows[$0]?.pid }
        )
        // A desktop hand-over's outrun activation can land late too.
        for activation in [raiseHandBack.activation, raiseHandBack.outrun]
            .compactMap({ $0 })
        where activation.anchor != id
            && now.timeIntervalSince(activation.at)
                < Self.selfRaiseEchoWindow
        {
            ours.insert(activation.pid)
        }
        raiseHandBack.anchorFront = .init(
            anchor: id,
            front: frontmostPIDProvider?(),
            at: now,
            ours: ours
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
    /// `anchor` took the focus.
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
        return !noted.ours.contains { owns(front: front, pid: $0) }
    }
}
