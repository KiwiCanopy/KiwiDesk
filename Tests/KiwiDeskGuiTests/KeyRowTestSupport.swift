import Foundation

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Shortcut rows asked for by what they run, since a test knows no id.
extension SettingsModel {
    /// The subject of the page's row that runs the action `key`, on
    /// `value` where one is given.
    func rowID(_ key: String, _ value: String? = nil) -> String {
        KeyRowTable.rows(config.layers).first {
            $0.key == key && (value == nil || $0.value == value)
        }?.id.uuidString ?? "no row runs \(key)"
    }

    func keyReach(_ key: String, value: String? = nil)
        -> RuleReachReading?
    {
        UUID(uuidString: rowID(key, value)).flatMap(keyReach)
    }
}
