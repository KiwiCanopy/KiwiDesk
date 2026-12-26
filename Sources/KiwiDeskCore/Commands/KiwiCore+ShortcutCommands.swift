import Foundation

/// The `shortcut.*` verbs (#1685 ▸ Ruling 6c). A shortcut loads only
/// from the files, so a write saves at once — the shortcut rows
/// alone, through the App Rules page's door at the encoder's default
/// reach, never a profile save. `set` binds a COMMAND `run` could
/// send, its Lua call built here, never raw Lua; it refuses a chord
/// or a command already bound in the layer, so it replaces nothing.
extension KiwiCore {
    func shortcutCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "shortcut.list":
            return shortcutPage().map { .ok(shortcutList($0)) }
                ?? Self.noShortcutPage
        case "shortcut.set":
            return setShortcut(args)
        case "shortcut.remove":
            return removeShortcut(args)
        case "shortcut.remove_sequence":
            return removeSequence(args)
        case "shortcut.set_sequence_key":
            return setSequenceKey(args)
        case "shortcut.name_sequence_key":
            return nameSequenceKey(args)
        case "shortcut.remove_sequence_key":
            return removeSequenceKey(args)
        case "shortcut.list_groups":
            return .ok(shortcutGroupList())
        default:
            return .fail("unknown command: \(command)")
        }
    }

    /// The rule snapshot and the live page a write edits; nil where
    /// `init.lua` owns the shortcuts or no saved profile is live.
    func shortcutPage() -> (RuleReachSnapshot, String)? {
        guard let snapshot = ruleReachSnapshot(),
            let page = profiles.currentName
        else { return nil }
        return (snapshot, page)
    }

    private func shortcutList(_ page: (RuleReachSnapshot, String)) -> JSONValue
    {
        let layers = page.0.storedKeyLayers(for: page.1)
        return .object([
            "profile": .string(page.1),
            "layers": .array(
                layers.map { layer in
                    .object([
                        "name": .string(layer.name),
                        "default": .bool(layer.isDefault),
                        "shortcuts": .array(
                            layer.bindings.filter { !$0.combo.isEmpty }.map(
                                Self.shortcutEntry
                            )
                        ),
                    ])
                }
            ),
        ])
    }

    private func setShortcut(_ args: [JSONValue]) -> CommandResponse {
        guard let chord = Self.chord(args.first) else { return Self.noChord }
        guard let name = args.dropFirst().first?.stringValue else {
            return .fail("expected a command")
        }
        let given: [JSONValue]
        if args.count == 3, let list = args[2].arrayValue {
            given = list
        } else {
            given = Array(args.dropFirst(2))
        }
        let lua: String
        switch ShortcutCall.lua(name, given) {
        case .failure(let refusal): return .fail(refusal.reason)
        case .success(let call): lua = call
        }
        guard let found = shortcutPage() else {
            return Self.noShortcutPage
        }
        var snapshot = found.0
        let page = found.1
        guard let layer = Self.defaultLayer(snapshot, page) else {
            return .fail("no default layer")
        }
        let key = RuleReachTable<String>.keyID(layer: layer, lua: lua)
        let table = snapshot.keyLayers
        if table.values(key, for: page).contains(where: {
            Self.sameChord($0, chord)
        }) {
            return .ok()
        }
        // Judged across the base and every profile, since a shared
        // row reaches them all: never a second chord for an action
        // (profiles-keymap.md ▸ one chord per layer), never a chord taken.
        let wanted = KeyBinding(combo: chord, lua: lua)
        for row in Self.rows(of: table, layer: layer)
        where NavigationChords.sameAction(row, wanted) {
            return .fail(
                "\(lua) is bound to \(row.combo); remove it first"
            )
        }
        if let taken = Self.chordTaken(chord, in: table, layer: layer) {
            return .fail(taken)
        }
        snapshot.keyTemplates[key] = KeyBinding(combo: chord, lua: lua)
        snapshot.keyLayers.applyKey(
            key,
            value: chord,
            reach: table.defaultReach(of: key, editing: page, isLoaded: true),
            editing: page
        )
        return writeShortcuts(snapshot)
    }

    private func removeShortcut(_ args: [JSONValue]) -> CommandResponse {
        guard let chord = Self.chord(args.first) else { return Self.noChord }
        guard let found = shortcutPage() else {
            return Self.noShortcutPage
        }
        var snapshot = found.0
        let page = found.1
        guard let layer = Self.defaultLayer(snapshot, page) else {
            return .fail("no default layer")
        }
        let map = snapshot.keyLayers.resolved(for: page)
        if RuleReachTable<String>.sequenceKey(
            on: chord,
            layer: layer,
            in: map
        ) != nil {
            return .fail(
                "\(chord) opens a key sequence; use shortcut.remove_sequence"
            )
        }
        // The rows `shortcut.list` shows, since an action can have more
        // than one (#4312).
        let rows = snapshot.storedKeyLayers(for: page)
            .first { $0.name == layer }?.bindings
        guard
            let row = rows?.first(where: {
                !$0.isSequence && Self.sameChord($0.combo, chord)
            }), let key = RuleReachTable<String>.key(of: row, layer: layer)
        else { return .fail("no shortcut on \(chord)") }
        do {
            try snapshot.removeKeyRow(
                key,
                value: row.combo,
                removal: snapshot.defaultRemoval(
                    key,
                    value: row.combo,
                    page: page
                ),
                editing: page
            )
        } catch {
            return .fail("shortcuts not saved: \(error)")
        }
        return writeShortcuts(snapshot)
    }

    /// Removes a whole key sequence by its leader (#3124), as
    /// `shortcut.remove` removes a row: at the default reach.
    private func removeSequence(_ args: [JSONValue]) -> CommandResponse {
        guard let chord = Self.chord(args.first) else { return Self.noChord }
        guard let found = shortcutPage() else {
            return Self.noShortcutPage
        }
        var snapshot = found.0
        let page = found.1
        guard let layer = Self.defaultLayer(snapshot, page),
            let key = RuleReachTable<String>.sequenceKey(
                on: chord,
                layer: layer,
                in: snapshot.keyLayers.resolved(for: page)
            )
        else { return .fail("no key sequence on \(chord)") }
        let table = snapshot.keyLayers
        snapshot.keyLayers.applyKey(
            key,
            value: nil,
            reach: table.defaultReach(of: key, editing: page, isLoaded: true),
            editing: page
        )
        return writeShortcuts(snapshot)
    }

    func writeShortcuts(_ snapshot: RuleReachSnapshot)
        -> CommandResponse
    {
        do {
            try saveRuleReach(snapshot, origin: .outside)
            return .ok()
        } catch {
            return .fail("shortcuts not saved: \(error)")
        }
    }

    /// Why `chord` is not free in `layer` — a row or a key
    /// sequence's leader holds it in the base or a profile — nil
    /// where it is free. Judged across them all, since a shared
    /// write reaches every profile (profiles-keymap.md ▸ one chord per
    /// layer).
    static func chordTaken(
        _ chord: String,
        in table: RuleReachTable<String>,
        layer: String
    ) -> String? {
        if let row = rows(of: table, layer: layer).first(where: {
            sameChord($0.combo, chord)
        }) {
            return "\(chord) runs \(row.lua); remove it first"
        }
        // A key sequence's leader holds its chord too (#1871, #3124).
        let maps =
            [table.base] + table.profiles.map { table.resolved(for: $0) }
        let leaders = maps.flatMap(\.keys).compactMap {
            RuleReachTable<String>.keyParts($0).layer == layer
                ? RuleReachTable<String>.leader(of: $0) : nil
        }
        if leaders.contains(where: { sameChord($0, chord) }) {
            return "\(chord) opens a key sequence; remove it first"
        }
        return nil
    }

    /// Every row `layer` holds in the base or any profile, an action's
    /// further ones too.
    static func rows(
        of table: RuleReachTable<String>,
        layer: String
    ) -> [KeyBinding] {
        table.allKeys.flatMap { key -> [KeyBinding] in
            // A key sequence's leader is judged on its own.
            guard !RuleReachTable<String>.isSequenceKey(key) else {
                return []
            }
            let parts = RuleReachTable<String>.keyParts(key)
            guard parts.layer == layer else { return [] }
            let combos =
                table.baseValues(key)
                + table.profiles.flatMap { table.values(key, for: $0) }
            return combos.map { KeyBinding(combo: $0, lua: parts.lua) }
        }
    }

    static func defaultLayer(
        _ snapshot: RuleReachSnapshot,
        _ page: String
    ) -> String? {
        snapshot.storedKeyLayers(for: page).first(where: \.isDefault)?.name
    }

    /// A chord `KeyCombo` can register, as given.
    static func chord(_ value: JSONValue?) -> String? {
        guard
            let text = value?.stringValue?
                .trimmingCharacters(in: .whitespaces),
            let combo = KeyCombo.parse(text)
        else { return nil }
        // Stored as the recorder and the seed spell it, so a plain
        // string compare (`takeOver`) finds it.
        return combo.comboString()
    }

    static func sameChord(_ a: String, _ b: String) -> Bool {
        KeyCombo.parse(a).map { $0 == KeyCombo.parse(b) } ?? false
    }

    static var noChord: CommandResponse {
        .fail("expected a chord such as ctrl+alt+h")
    }

    static var noShortcutPage: CommandResponse {
        .fail(
            "The shortcut verbs need a saved profile live and a "
                + "config that init.lua does not own"
        )
    }
}
