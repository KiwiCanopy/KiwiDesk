import Foundation

/// The defaults a release added after the first-run seed, by
/// generation (#2211). A seed carries every generation, so a
/// fresh install has nothing to top up; an install that predates
/// a generation gets its rows once, where free.
extension DefaultKeybindings {
    /// The newest generation. A release that adds a default row
    /// bumps it and lists the rows in `rows(ofGeneration:)`.
    public static let newestGeneration = 19

    /// The rows generation `number` introduced, built from today's
    /// rows: an install not yet topped up gets the current chord
    /// even where a later release re-chorded one. Undo sits on
    /// `undoKey` (#3599, `layoutUndoKey`).
    public static func rows(
        ofGeneration number: Int,
        undoKey: String = "z"
    ) -> [KeyBinding] {
        switch number {
        // 2.3.0: the Space steps and the Space history (#1655).
        case 1: spaceStepRows() + spaceHistoryRows()
        // 3.0.0: the layout keys (#453, #762).
        case 2: [nextLayoutRow(), previousLayoutRow(), layoutPickerRow()]
        // 3.0.0: Jump to window (#1875), a generation of its own
        // since installs had already taken 2 from release/3.0.0.
        case 3: [jumpToWindowRow()]
        // 3.0.0: KiwiVision (#2103).
        case 4: [kiwiVisionRow()]
        // 3.1.0: Reset sizes in this Space (#2303).
        case 5: [resetSizesRow()]
        // The bars' shortcuts (#761).
        case 6: barRevealRows()
        // Maximize (#2448).
        case 7: [maximizeRow()]
        // Pocket (#2446).
        case 8: [pocketRow()]
        // Toggle Pocket (#2675).
        case 9: [pocketWindowRow()]
        // The Pocket's list (#2974).
        case 10: [pocketListRow()]
        // Maximize Height and Width (#3062).
        case 11: directionalMaximizeRows()
        // Tiling off for this Space (#3008).
        case 12: [toggleTilingRow()]
        // The Spaces side on ⌃⌥O (#1229, #3167).
        case 13: [desktopOverviewRow()]
        // The window switcher's last-app opener on ⌥⇥ (#3135).
        case 14: [windowSwitcherLastAppRow()]
        // Undo and redo the arrangement (#3515).
        case 15: layoutUndoRows(key: undoKey)
        // The look picker on ⌃⌥⇧L (#3038).
        case 16: [lookPickerRow()]
        // The clipboard history on ⌃⌥B (#4167).
        case 17: [clipboardHistoryRow()]
        // Through the temporary Spaces on ⌃⌥0 (#4530).
        case 18: [temporarySpaceRow()]
        // The Space overview on ⌃⌥⌘↑ (#4528).
        case 19: [spaceOverviewRow()]
        default: []
        }
    }

    /// The rows of every generation above `mark` whose action no
    /// row in `existing` binds and whose chord is free, each on
    /// `base` (#2460), undo on `undoKey` or, where a row holds it,
    /// on `z` (#3599, `freeUndoKey`). Additive, like
    /// `desktopTopUp`: a row the user deleted after its generation
    /// was offered stays deleted.
    public static func generationTopUp(
        existing: [KeyBinding],
        above mark: Int,
        base: ShortcutBase,
        undoKey: String = "z"
    ) -> [KeyBinding] {
        guard mark < newestGeneration else { return [] }
        // As registered: a Hyper row holds its bare chord (#1870).
        var taken = Set(
            existing.compactMap { KeyCombo.parse($0.combo)?.registered }
        )
        var bound = Set(existing.map(\.lua))
        var added: [KeyBinding] = []
        // The pair's own rows never take its key from itself.
        let pair = Set(layoutUndoRows(key: undoKey).map(\.lua))
        let undo = freeUndoKey(
            undoKey,
            among: existing.filter { !pair.contains($0.lua) },
            base: base
        )
        for number in (max(mark, 0) + 1)...newestGeneration {
            for seeded in rows(ofGeneration: number, undoKey: undo) {
                let row = base.rebased(seeded)
                guard !bound.contains(row.lua),
                    let combo = KeyCombo.parse(row.combo),
                    taken.insert(combo.registered).inserted
                else { continue }
                bound.insert(row.lua)
                added.append(row)
            }
        }
        return added
    }
}
