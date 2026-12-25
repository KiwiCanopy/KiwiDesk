import Foundation
import KiwiDeskCore

/// Personal's one open row (#4152): a Lua binding in its well, or a
/// key sequence with its keys under it, where one Lua key's well may
/// be open too. Kept on `nav`, since the lazy page drops a row's own
/// state as it scrolls away.
enum OpenShortcutRow: Equatable {
    case lua(OpenLuaWell)
    case sequence(UUID, key: OpenLuaWell?)

    /// The row of the page, never the key inside it.
    var id: UUID {
        switch self {
        case .lua(let well): well.id
        case .sequence(let id, _): id
        }
    }

    /// The well with the caret, a binding's or a sequence key's.
    var well: OpenLuaWell? {
        switch self {
        case .lua(let well): well
        case .sequence(_, let key): key
        }
    }

    /// The row once its well closes: a sequence stays open.
    var closingWell: OpenShortcutRow? {
        switch self {
        case .lua: nil
        case .sequence(let id, _): .sequence(id, key: nil)
        }
    }
}

/// The Lua being edited in its well.
struct OpenLuaWell: Equatable {
    let id: UUID
    /// What Cancel puts back: the row's as the well opened, or as the
    /// last Save left it.
    let lua: String
    let group: String
    /// A sequence's key whole, whose title, icon and earlier action
    /// Cancel restores too. Nil over a binding, whose title and icon
    /// stand on its line.
    var key: KeyBinding?
    /// Made by Add binding and never saved, so Cancel may take it.
    var isNew = false
}

extension SettingsNavigation {
    var luaWell: OpenLuaWell? { openRow?.well }

    /// Closes the well alone; a sequence around it stays open.
    mutating func closeWell() {
        openRow = openRow?.closingWell
    }
}
