import Foundation

/// The "Shortcuts use" switch over the files (#2460), for a Save of
/// the Settings draft and `set_shortcut_base` alike.
extension RuleReachSnapshot {
    /// Moves the files onto the base `page` is on, `page` having moved
    /// already (`ShortcutBaseSwitch.apply`): every shared row moves but
    /// one the page kept on its old chord, and the tombstones follow —
    /// the gesture map's keys likewise (#3444): a key the page still
    /// binds is one it kept, a pinned seed included. `moved` names
    /// Spaces the page renamed, and `stored` gives a row as the files
    /// still have it (#4441).
    public mutating func moveBases(
        with page: GuiConfig,
        for editing: String?,
        moved: Set<SpaceID> = [],
        stored: (KeyBinding) -> KeyBinding = { $0 }
    ) throws {
        try moveShortcutBase(
            onto: page.shortcutBase,
            liveSpaces: Set(page.spaces).union(moved),
            editing: editing,
            pageMoved: { stuck in
                page.layers.contains { held in
                    held.name == stuck.layer
                        && held.bindings.contains {
                            stored($0).lua == stuck.row.lua
                                && KeyCombo.equivalent(
                                    $0.combo,
                                    stuck.target
                                )
                        }
                }
            }
        ) { layer, row in
            page.layers.contains { held in
                held.name == layer
                    && held.bindings.contains {
                        $0.combo == row.combo && stored($0).lua == row.lua
                    }
            }
        }
        try moveGestureBase(
            onto: page.shortcutBase,
            editing: editing,
            pageMoved: { page.gesture[$0.layer][$0.key]?.action != nil }
        ) {
            page.gesture[$0.layer][$0.key]?.action != nil
        }
    }
}
