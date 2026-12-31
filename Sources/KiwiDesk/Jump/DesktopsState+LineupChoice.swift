import KiwiDeskCore

/// Choosing the lineup a move shows (#4472): ⌃⌘1–9 by the strip's own
/// numbers, and VoiceOver's named actions on a Space line.
extension DesktopsState {
    /// The lineups that can show and hold `space`, in strip order.
    func lineups(holding space: SpaceID) -> [String] {
        showableLineups.filter { $0.spaces.contains(space) }.map(\.name)
    }

    /// Those holding the selected line's Space.
    private var holders: [String] {
        place.flatMap { target($0) }.map { lineups(holding: $0.space) }
            ?? []
    }

    /// Whether there is a window to move: a picked one, else yours.
    var hasWindowToMove: Bool {
        isCarrying || overview.yours != nil
    }

    /// The numbers ⌃⌘1–9 offers for the selected line; none where
    /// fewer than two lineups hold its Space, since ⌃⌘↩ says it all.
    var lineupChoices: [Int] {
        let holding = holders
        guard offersMoveLineup, hasWindowToMove, !matchesNothing,
            holding.count > 1
        else { return [] }
        return showableLineups.filter { holding.contains($0.name) }
            .compactMap { number(of: $0) }
    }

    /// Whether the strip dims `lineup`: a carry leaves lit only the
    /// ones that hold the selected line's Space.
    func dims(_ lineup: DesktopOverview.Lineup) -> Bool {
        isCarrying && !holders.contains(lineup.name)
    }

    /// The lineups VoiceOver offers on `place`, past nine too.
    func lineupActions(_ place: DesktopsPlace) -> [String] {
        guard hasWindowToMove, let target = target(place) else { return [] }
        return lineups(holding: target.space)
    }
}
