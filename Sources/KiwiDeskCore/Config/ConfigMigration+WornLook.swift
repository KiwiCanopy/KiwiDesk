import Foundation

/// What the steps that move an unchanged wearer of a retuned
/// bundled look share (#3927, #4080, #4090): where a look is worn or
/// saved, per file shape, and whether stored values are the look's.
extension ConfigMigration {
    /// `node` with its worn looks rewritten: `settings` takes a
    /// `TilingSettings` object, `look` the shared look's body, and
    /// `saved` a look in the library, left alone where nil. Each
    /// answers nil for a value it leaves.
    static func rewritingWornLooks(
        in node: Any,
        settings: ([String: Any]) -> [String: Any]?,
        look: ([String: Any]) -> [String: Any]?,
        saved: (([String: Any]) -> [String: Any]?)?
    ) -> (Any, Bool) {
        guard var root = node as? [String: Any] else { return (node, false) }
        var changed = false
        func edit(
            _ key: String,
            _ body: ([String: Any]) -> [String: Any]?
        ) {
            if let object = root[key] as? [String: Any] {
                guard let out = body(object) else { return }
                root[key] = out
                changed = true
            } else if let list = root[key] as? [[String: Any]] {
                let out = list.map { body($0) }
                guard out.contains(where: { $0 != nil }) else { return }
                root[key] = zip(list, out).map { $1 ?? $0 }
                changed = true
            }
        }
        switch shape(of: root) {
        case .profile:
            edit(glassSettingsKey, settings)
        case .gui:
            edit("look", look)
        case .looks:
            if let saved { edit("looks", saved) }
        case .bundle:
            edit("config") { rewriting("look", of: $0, look) }
            edit("profiles") {
                rewriting(glassSettingsKey, of: $0, settings)
            }
            if let saved { edit("looks", saved) }
        case .palettes:
            break
        }
        return (root, changed)
    }

    private static func rewriting(
        _ key: String,
        of object: [String: Any],
        _ body: ([String: Any]) -> [String: Any]?
    ) -> [String: Any]? {
        guard let child = object[key] as? [String: Any],
            let out = body(child)
        else { return nil }
        var object = object
        object[key] = out
        return object
    }

    /// The value a `TilingSettings` object holds at a look path.
    static func lookValue(
        at path: String,
        in settings: [String: Any]
    ) -> Any? {
        let parts = path.split(separator: ".").map(String.init)
        return (settings[parts[0]] as? [String: Any])?[parts[1]]
    }

    /// Whether the values `read` answers are the frozen look's. What
    /// the look took from Glass may be absent, what it authored may
    /// not. `fill` is the bar fill it set over its palette's, if any.
    static func wears(
        palette: String,
        fill: String? = nil,
        authored: [String: Any],
        fromGlass: [String: Any],
        _ read: (String) -> Any?
    ) -> Bool {
        guard wearsPalette(palette, fill: fill, read) else { return false }
        for (path, value) in authored {
            guard let held = read(path), same(held, value) else {
                return false
            }
        }
        for (path, value) in fromGlass {
            if let held = read(path), !same(held, value) { return false }
        }
        return true
    }

    /// Whether the colours `read` answers are the frozen palette's, the
    /// bar in `fill` where given. An absent colour reads the shipped
    /// one, as the decoder completes it.
    static func wearsPalette(
        _ palette: String,
        fill: String? = nil,
        _ read: (String) -> Any?
    ) -> Bool {
        guard
            var colors = handleStampPalettes.first(where: {
                $0.name == palette
            })?.colors
        else { return false }
        if let fill { colors["kiwishelf.fill_color"] = fill }
        let shipped = handleStampShipped
        for (path, hex) in shipped.merging(colors, uniquingKeysWith: { $1 }) {
            let held = read(path) as? String
            guard ColorPalette.sameColor(hex, held ?? shipped[path] ?? "")
            else { return false }
        }
        return true
    }

    private static func same(_ held: Any, _ value: Any) -> Bool {
        (held as? NSObject)?.isEqual(value) ?? false
    }
}
