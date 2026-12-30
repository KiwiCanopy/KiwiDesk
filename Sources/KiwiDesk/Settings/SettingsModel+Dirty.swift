import Foundation
import KiwiDeskCore

/// Draft state diffing (`SettingsDraftDiff`, #678 turn 9).
extension SettingsModel {
    /// Recomputes dirty status and draft modification count
    /// (`SettingsDraftDiff`).
    func recomputeDirty() {
        let staged = stagedOutsideConfig
        isDirty =
            config != cleanConfig
            || luaSource != cleanLuaSource
            || staged > 0
        draftChangeCount = isDirty ? draftDiff.total + staged : 0
    }

    /// The draft's staged writes the config comparison cannot see,
    /// which `isDirty` reads: a checklist change, which may reach
    /// only OTHER profiles (#1393), plus `stagedProfileWrites`.
    var stagedOutsideConfig: Int {
        reachDiffRows().count + stagedProfileWrites
    }

    /// The staged writes that always land in a profile's file — a
    /// look switch, a screen renumber — which the Starter's Save
    /// (`profileOwnedChanged`) reads beside Core's reach verdict;
    /// a new staged write of that kind joins here (#3785).
    var stagedProfileWrites: Int {
        lookReachDiffRows().count + (screenNumbersEdited ? 1 : 0)
    }

    /// The draft against its baseline, walked once per write to
    /// either: the save pill's rows and the dirty count both read it
    /// on every render (#3060, `DraftDiffCacheTests`).
    var draftDiff: SettingsDraftDiff {
        if let value = draftMemo.value { return value }
        let value = SettingsDraftDiff.between(
            config: config,
            cleanConfig: cleanConfig,
            luaSource: luaSource,
            cleanLuaSource: cleanLuaSource,
            draftLog: draftLog
        )
        draftMemo.value = value
        return value
    }
}

/// The last draft diff, dropped by every write to the five inputs it
/// walks: `config`, `cleanConfig`, `luaSource`, `cleanLuaSource`,
/// `draftLog`.
/// Keyed on the writes, never the values: `GuiConfig ==` skips
/// fields the walk reads (a binding's id, a Desktop entry's name).
struct DraftDiffMemo {
    var value: SettingsDraftDiff?

    mutating func bump() { value = nil }
}
