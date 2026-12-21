import Foundation
import KiwiDeskCore

/// The Shortcuts side while it is open (#2246): its sheet, the
/// column plan it lays out in (#3570 ▸ Ruling 5), the column count
/// the first plan after entering sets and typing holds, and the
/// scroll its keys last asked for (#4016 ▸ Ruling).
struct ShortcutsSide {
    /// Changed only through `JumpModel.editSheet`, which plans it.
    var sheet: ShortcutsSheet
    var columns = ShortcutsColumnPlan.empty
    var count: Int?
    var scroll = SheetScroll()
}

/// What the Shortcuts side reads and does outside the panel; the
/// controller wires them.
struct ShortcutsDoors {
    /// Reads the active layer's shortcuts now; nil where `init.lua`
    /// owns them.
    var load: () -> ShortcutsReference? = { nil }
    /// Opens Settings on the Shortcuts page.
    var edit: () -> Void = {}
}
