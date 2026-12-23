import Foundation

/// The Space Bar's lineup cell and its list (#4230).
extension KiwiCore {
    /// The cell every bar draws, or nil where it is switched off or
    /// there is no lineup it could show. Judged while the bar is
    /// built: `lineupHistory.current` settles after the repaint.
    func spaceBarLineup(style: SpaceBarLook) -> SpaceBarLineup? {
        guard style.showLineup else { return nil }
        let readings = lineupReadings
        guard readings.contains(where: { $0.offered || $0.temporary })
        else { return nil }
        guard let current = currentLineup(in: readings) else {
            return SpaceBarLineup.none
        }
        return SpaceBarLineup(
            name: current.lineup.name,
            glyph: lineupGlyph(current),
            temporary: current.temporary
        )
    }

    /// A temporary lineup's hourglass, else its icon, else its name
    /// cut as a Space's is.
    private func lineupGlyph(_ reading: LineupReading) -> SpaceGlyph {
        reading.temporary
            ? .symbol(SpaceBarItemView.Marker.temporary.symbol)
            : Self.identifierGlyph(
                name: reading.lineup.name,
                icon: reading.lineup.icon
            )
    }

    /// What a click on the cell opens: the lineups for the connected
    /// screen count, the current one checked, one with no Space to
    /// show greyed with that reason.
    func lineupListRows() -> [BarMenuRow] {
        let readings = lineupReadings
        let current = currentLineup(in: readings)?.lineup.name
        return readings.filter(\.offered).map { reading in
            let name = reading.lineup.name
            return .action(
                lineupTitle(reading),
                enabled: reading.showable,
                checked: name == current,
                symbol: lineupRowSymbol(reading),
                subtitle: reading.showable
                    ? nil
                    : L("bar.menu.lineup.no_space", "No Space to show")
            ) { [weak self] in
                self?.execute(Self.focusLineupCommand, args: [.string(name)])
            }
        }
    }

    /// An icon that is no symbol — an emoji, a character — leads the
    /// name, since a menu row's image column takes symbols alone.
    private func lineupTitle(_ reading: LineupReading) -> String {
        let lineup = reading.lineup
        guard !reading.temporary, let icon = lineup.icon, !icon.isEmpty,
            !Self.iconIsSymbol(icon)
        else { return lineup.name }
        return "\(icon) \(lineup.name)"
    }

    private func lineupRowSymbol(_ reading: LineupReading) -> String? {
        if reading.temporary {
            return SpaceBarItemView.Marker.temporary.symbol
        }
        return reading.lineup.icon.flatMap {
            !$0.isEmpty && Self.iconIsSymbol($0) ? $0 : nil
        }
    }
}
