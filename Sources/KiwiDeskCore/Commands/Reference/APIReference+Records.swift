import Foundation

/// Command and API reference registry tables (`APIRecordCensusTests`, #1033).
extension APIReference {
    /// Default top-level Lua table name.
    public static let coreGroup = "KiwiDesk"

    /// Unified core command records (`APIRecordCensusTests`).
    public static let coreRecords: [String: APIRecord] =
        coreRecordTables.reduce(into: [:]) { merged, table in
            merged.merge(table) { keep, _ in keep }
        }

    /// The tables `coreRecords` merges, read by the duplicate check
    /// too, so a table added here is checked.
    static let coreRecordTables = [
        coreWindowRecords, coreSettingRecords, profileRecords,
        arrangementRecords, lineupRecords, appRecords, syncRecords,
        windowMoveRecords, appActRecords,
    ]

    /// Duplicate core record keys detected by `APIRecordCensusTests`.
    static var duplicateCoreRecordKeys: Set<String> {
        var seen = Set<String>()
        var duplicates = Set<String>()
        for key in coreRecordTables.flatMap(\.keys) {
            if !seen.insert(key).inserted { duplicates.insert(key) }
        }
        return duplicates
    }

    /// Records grouped by namespace table.
    public static let namespaceRecords: [String: [String: APIRecord]] = [
        "animations": animationsRecords,
        "stack": stackRecords,
        "bsp": bspRecords,
        "scroll": scrollRecords,
        "space_bar": spaceBarRecords,
        "app_bar": appBarRecords,
        "kiwishelf": kiwishelfRecords,
        "grid": gridRecords,
        "monocle": monocleRecords,
        "track": trackRecords,
        "mouse": mouseRecords,
        "scroll_gesture": scrollGestureRecords,
        "gesture": gestureRecords,
        "quit": quitRecords,
        "drag": dragRecords,
        "border": borderRecords,
        "sticky": stickyRecords,
        "floating": floatingRecords,
        "pocket": pocketRecords,
        "maximize": maximizeRecords,
        "tiling": tilingRecords,
        "kiwivision": kiwivisionRecords,
        "kiwihub": kiwihubRecords,
        "space_overview": spaceOverviewRecords,
        "clipboard": clipboardRecords,
        "look": lookRecords,
        "palette": paletteRecords,
        "app_rule": appRuleRecords,
        "layer": layerRecords,
        "shortcut": shortcutRecords,
    ]
}

/// Invocation channels reachable by a command (#37).
public enum APIChannel: String, Sendable, Equatable {
    case both
    case lua
    case cli
}

/// Command entry reported by `list_commands` (#1033).
public struct APIEntry: Sendable, Equatable {
    public let group: String
    public let name: String
    public let command: String?
    public let aliases: [String]
    public let channel: APIChannel
    public let record: APIRecord

    /// Qualified command call string.
    public var qualifiedName: String {
        group == APIReference.coreGroup
            ? name : "\(group).\(name)"
    }
}
