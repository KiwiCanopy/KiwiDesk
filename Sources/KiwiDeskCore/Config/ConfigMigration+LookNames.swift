import Foundation

/// Carries two bundled looks' new names into what stores one:
/// Taskbar is Kiwi 11 and Classic is KiwiOS 09 (#3927,
/// `LookNamesMigrationTests`). Three values hold such a name: a
/// binding's `lua` that is exactly `look.apply("<name>")`, the
/// `drawn` key of a look's wallpaper, and a saved look the user had
/// given a name that is now bundled, which takes a free one. Freer
/// Lua and `init.lua` stay the user's.
extension ConfigMigration {
    /// The formats this step introduced, per shape, spelled as
    /// history: above them `Kiwi 11` names the bundled look.
    static let lookNamesProfileFormat = 50
    static let lookNamesGuiFormat = 30
    static let lookNamesLookFormat = 7
    static let lookNamesBundleFormat = 63

    static let lookNamesRenamed = [
        "Taskbar": "Kiwi 11", "Classic": "KiwiOS 09",
    ]
    static let lookNamesLuaKey = "lua"
    static let lookNamesDrawnKey = "drawn"
    static let lookNamesLooksKey = "looks"
    static let lookNamesNameKey = "name"

    @Sendable
    static func migratingLookNames(_ data: Data) -> Data? {
        guard belowLookNamesFloor(data) else { return nil }
        return surgicallyApplying(
            data,
            rewriting: withLookNames,
            editing: lookNamesText
        )
    }

    /// Whether `data` is below the formats the 6.3.0 look steps
    /// share; `migratingSolidTaskbar` asks the same.
    static func belowLookNamesFloor(_ data: Data) -> Bool {
        guard
            let root = try? JSONSerialization.jsonObject(with: data)
                as? [String: Any]
        else { return false }
        let format = root["format"] as? Int ?? 0
        switch shape(of: root) {
        case .bundle: return format < lookNamesBundleFormat
        case .profile: return format < lookNamesProfileFormat
        case .gui: return format < lookNamesGuiFormat
        case .looks: return format < lookNamesLookFormat
        case .palettes: return false
        }
    }

    /// An exported look file, ungated: its `lookExportSteps` entry
    /// is the floor. Its own name stays, since an import already
    /// gives a taken name a free one.
    @Sendable
    static func migratingLookNamesExport(_ data: Data) -> Data? {
        surgicallyApplying(
            data,
            rewriting: { drawnRenamed(in: $0) },
            editing: { _ in nil }
        )
    }

    private static func withLookNames(_ node: Any) -> (Any, Bool) {
        let (drawn, drew) = drawnRenamed(in: node)
        let looks =
            (drawn as? [String: Any])?[lookNamesLooksKey]
            as? [[String: Any]]
        let freed = looks.map(freeingLookNames)
        let (bound, rebound) = rewritingValues(
            of: drawn,
            at: lookNamesLuaKey
        ) {
            ($0 as? String).flatMap {
                renamedLookCall($0, freed: freed?.names)
            }
        }
        guard var root = bound as? [String: Any],
            let freed, !freed.names.isEmpty
        else { return (bound, drew || rebound) }
        root[lookNamesLooksKey] = freed.looks
        return (root, true)
    }

    private static func drawnRenamed(in node: Any) -> (Any, Bool) {
        rewritingValues(of: node, at: lookNamesDrawnKey) {
            ($0 as? String).flatMap { lookNamesRenamed[$0] }
        }
    }

    /// `lua` with its look renamed when it is exactly the one call,
    /// else nil. A call naming a look the user had saved under a new
    /// bundled name follows it to the name in `freed`; with no
    /// library in the file that is nil, and the first free name is
    /// taken to be number 2.
    static func renamedLookCall(
        _ lua: String,
        freed: [String: String]? = nil
    ) -> String? {
        for prefix in ["look.apply(\"", "KiwiDesk.look.apply(\""] {
            guard lua.hasPrefix(prefix), lua.hasSuffix("\")") else {
                continue
            }
            let name = String(lua.dropFirst(prefix.count).dropLast(2))
            var next = lookNamesRenamed[name] ?? freed?[name]
            if freed == nil, lookNamesRenamed.values.contains(name) {
                next = "\(name) 2"
            }
            return next.map { "\(prefix)\($0)\")" }
        }
        return nil
    }

    /// `looks` with each name now bundled followed by the first
    /// number no saved look holds, and the names that moved.
    private static func freeingLookNames(
        _ looks: [[String: Any]]
    ) -> (looks: [[String: Any]], names: [String: String]) {
        var out = looks
        var held = Set(looks.compactMap { $0[lookNamesNameKey] as? String })
        var names: [String: String] = [:]
        for index in out.indices {
            guard let name = out[index][lookNamesNameKey] as? String,
                lookNamesRenamed.values.contains(name)
            else { continue }
            var number = 2
            while held.contains("\(name) \(number)") { number += 1 }
            let free = "\(name) \(number)"
            out[index][lookNamesNameKey] = free
            held.insert(free)
            names[name] = free
        }
        return (out, names)
    }

    /// The drawn names and the calls renamed where they stand; a
    /// saved look's own name is left to the envelope's fallback.
    private static func lookNamesText(_ text: String) -> Data? {
        var out = text
        for (old, new) in lookNamesRenamed {
            out = out.replacingOccurrences(
                of: "(\"\(lookNamesDrawnKey)\"\\s*:\\s*)\"\(old)\"",
                with: "$1\"\(new)\"",
                options: .regularExpression
            )
            out = out.replacingOccurrences(
                of: "\"((?:KiwiDesk\\.)?look\\.apply)"
                    + "\\(\\\\\"\(old)\\\\\"\\)\"",
                with: "\"$1(\\\\\"\(new)\\\\\")\"",
                options: .regularExpression
            )
        }
        return out == text ? nil : Data(out.utf8)
    }
}
