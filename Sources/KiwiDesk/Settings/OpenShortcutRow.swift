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
}

/// The Lua being edited in its well.
struct OpenLuaWell: Equatable {
    let id: UUID
    /// What Cancel puts back: the row's as the well opened, or as the
    /// last Save left it.
    let lua: String
    let group: String
    /// A sequence key's title and icon, which stand in its well; a
    /// binding's stand on its line and are no part of Cancel.
    var face: Face?
    /// Made by Add binding and never saved, so Cancel may take it.
    var isNew = false

    struct Face: Equatable {
        let desc: String
        let symbol: String
    }
}

extension SettingsNavigation {
    /// The open row's well. Setting it leaves an open sequence open.
    var luaWell: OpenLuaWell? {
        get { openRow?.well }
        set {
            if case .sequence(let id, _) = openRow {
                openRow = .sequence(id, key: newValue)
            } else {
                openRow = newValue.map(OpenShortcutRow.lua)
            }
        }
    }
}
