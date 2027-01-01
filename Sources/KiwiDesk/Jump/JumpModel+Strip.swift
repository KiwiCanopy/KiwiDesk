import Foundation
import KiwiDeskCore

/// The Windows side's list words, and its app strip (#3135): ← →
/// walk the strip while the field is empty, a click picks a tile,
/// and the last-app opener lands it on the app of the window used
/// just before. VoiceOver hears the tile and the row it selects.
extension JumpModel {
    /// What VoiceOver hears when the results change.
    var resultsSpoken: String {
        guard list.rowCount == 0 else {
            return L(
                "jump.ax.results",
                "Results: %1$d",
                list.pickCount
            )
        }
        return emptyText
    }

    /// The line an empty list shows.
    var emptyText: String {
        // A query on All searched the apps too (#3704).
        if !JumpSearch.isBlank(list.query), list.tile == 0 {
            return JumpAppText.noResults
        }
        return list.snapshot.entries.isEmpty
            && list.snapshot.leftOut.isEmpty
            ? L("jump.empty.other", "No other windows")
            : L("jump.empty.no_match", "No open windows match")
    }

    /// Reports a list change; a strip that appears with it slides
    /// the panel instead of snapping it (#3168).
    func listChanged(stripWas: Bool) {
        if list.stripShown == stripWas {
            onResultsChange()
        } else {
            onStripToggle()
        }
    }

    /// One tile along the strip, wrapping on a fresh press (#2897).
    func stepTile(_ delta: Int, wrap: Bool) {
        let before = list.tile
        let held = release != nil
        moveStrip {
            $0.stepTile(delta, wrap: wrap)
            if held, $0.tile != before { $0.withholdExtra() }
        }
        if list.tile != before { announceTile() }
    }

    /// A click on tile `index`; a tile the query dims takes none.
    func clickTile(_ index: Int) {
        guard scope == .windows, list.tileMatches(index),
            index != list.tile
        else { return }
        touched = true
        stayOpen()
        moveStrip { $0.pickTile(index) }
        announceTile()
    }

    /// The last-app opener: the strip on row 1's app, row 1 kept.
    func openOnLastApp() {
        guard scope == .windows else { return }
        moveStrip { $0.pickLastApp() }
    }

    /// The tile's name and what the list now selects.
    private func announceTile() {
        let name = list.stripApp.map(\.name) ?? JumpStripText.allName
        let row =
            list.selection.map { _ in selectionSpoken }
            ?? list.yours.map(JumpStripText.yoursSpoken)
        // Rows with none selected: an extra window was withheld.
        if row == nil, list.pickCount > 0 { return onAnnounce(name) }
        onAnnounce(JumpStripText.moved(tile: name, row: row ?? emptyText))
    }
}
