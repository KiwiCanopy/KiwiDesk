import Foundation

/// The verbs that show a lineup (#3821 rulings 7, 11, 13): by name,
/// the next or previous in definition order, or the one last left.
/// Each shows every live cell through `switchSpace`'s
/// `alsoShowing`, the one pass `focus_spaces` takes.
extension KiwiCore {
    nonisolated static let focusLineupCommand = "focus_lineup"
    static let focusLineupNextCommand = "focus_lineup_next"
    static let focusLineupPreviousCommand = "focus_lineup_previous"
    static let focusLineupLastCommand = "focus_lineup_last"

    func lineupFocusCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case Self.focusLineupNextCommand:
            return focusLineupInOrder(by: 1)
        case Self.focusLineupPreviousCommand:
            return focusLineupInOrder(by: -1)
        case Self.focusLineupLastCommand:
            return focusLineupLast()
        default:
            guard let name = args.first?.stringValue, !name.isEmpty else {
                return .fail("expected a lineup name")
            }
            return focusLineup(named: name)
        }
    }

    /// Shows every live cell of the lineup named `name` in one pass;
    /// an area it leaves out stays as it is (ruling 2). The focus
    /// goes to the lineup's focus cell; with none, or a dead one, it
    /// stays in its area (rulings 6, 23). `landing`, one of its live
    /// cells' Spaces, takes it instead (#4528).
    func focusLineup(
        named name: String,
        landingOn landing: SpaceID? = nil
    ) -> CommandResponse {
        guard
            let reading = lineupReadings.first(where: {
                $0.lineup.name == name
            })
        else { return .fail("no lineup named \(name)") }
        guard reading.offered else {
            return .fail(Self.otherScreenCount(reading.lineup))
        }
        let members = reading.liveCells.map(\.space)
        guard !members.isEmpty else {
            return .fail(
                "A lineup shows only cells whose Space is still in "
                    + "their area"
            )
        }
        let focus = landing ?? lineupFocus(of: reading)
        lineupHistory.willShow(name)
        switchSpace(
            to: focus,
            warp: focus != state.workspaces.activeSpace,
            alsoShowing: members.filter { $0 != focus }
        )
        return .ok()
    }

    /// The refusal of a lineup for another screen count.
    static func otherScreenCount(_ lineup: Lineup) -> String {
        "A lineup shows only with the screen count it is for: "
            + "\(lineup.count)"
    }

    /// The Space a shown `reading` focuses; it has a live cell.
    func lineupFocus(of reading: LineupReading) -> SpaceID {
        let live = reading.liveCells
        return live.first { $0.slot == reading.lineup.focus }?.space
            ?? focusStaying(among: live.map(\.space))
    }

    /// The next (+1) or previous (−1) lineup in definition order,
    /// from the current one, else the one last left; a lineup for
    /// another screen count or with no live cell is skipped. It
    /// wraps unless `focus_wrap` is off.
    func focusLineupInOrder(by step: Int) -> CommandResponse {
        settleLineup()
        let readings = lineupReadings
        let showable = Set(
            readings.filter(\.showable).map(\.lineup.name)
        )
        guard
            let target = Self.lineupStep(
                readings.map(\.lineup.name),
                from: lineupHistory.current ?? lineupHistory.left.first,
                by: step,
                wrap: focusWrap.mode != .off,
                landsOnAnchor: lineupHistory.current == nil,
                eligible: showable.contains
            )
        else {
            bumpAtSpaceEnd(step)
            return .fail(
                "no \(step < 0 ? "previous" : "next") lineup to show"
            )
        }
        return focusLineup(named: target)
    }

    /// `focus_lineup_last` (ruling 13): the lineup last left — the
    /// one shown before the current one, or the one an area changed
    /// by hand broke. Repeated, it toggles between two.
    func focusLineupLast() -> CommandResponse {
        settleLineup()
        let current = lineupHistory.current
        let showable = Set(
            lineupReadings.filter(\.showable).map(\.lineup.name)
        )
        guard
            let target = lineupHistory.last({
                $0 != current && showable.contains($0)
            })
        else {
            bumpAtSpaceEnd(-1)
            return .fail("no last lineup to show")
        }
        return focusLineup(named: target)
    }

    /// The name `step` places from `anchor` in `names`, the first
    /// `eligible` accepts; nil past an end without `wrap`, or back
    /// at `anchor` unless `landsOnAnchor` — an anchor left, not
    /// shown, may show again. With no anchor in `names`, a step
    /// starts outside the end it walks away from.
    static func lineupStep(
        _ names: [String],
        from anchor: String?,
        by step: Int,
        wrap: Bool,
        landsOnAnchor: Bool = false,
        eligible: (String) -> Bool
    ) -> String? {
        let count = names.count
        guard count > 0, step != 0 else { return nil }
        var index =
            anchor.flatMap { names.firstIndex(of: $0) }
            ?? (step > 0 ? -1 : count)
        for _ in 0..<count {
            index += step.signum()
            if wrap {
                index = (index % count + count) % count
            } else if !names.indices.contains(index) {
                return nil
            }
            if names[index] == anchor, !landsOnAnchor { return nil }
            if eligible(names[index]) { return names[index] }
        }
        return nil
    }
}
