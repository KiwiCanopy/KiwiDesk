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
        let table = snapshot.keyLayers
        let wanted = KeyRow(
            layer: layer,
            binding: KeyBinding(combo: chord, lua: lua)
        )
        if table.rows(for: page).contains(where: {
            $0.sharesAction(with: wanted)
                && Self.sameChord($0.binding.combo, chord)
        }) {
            return .ok()
        }
        // Judged across the base and every profile, since a shared
        // row reaches them all: never a second chord for an action
        // (profiles-keymap.md ▸ one chord per layer), never a chord taken.
        for row in Self.rows(of: table, layer: layer)
        where !row.isSequence
            && NavigationChords.sameAction(row, wanted.binding)
        {
            return .fail(
                "\(lua) is bound to \(row.combo); remove it first"
            )
        }
        if let taken = Self.chordTaken(chord, in: table, layer: layer) {
            return .fail(taken)
        }
        return writeShortcuts(&snapshot, page) {
            $0.add(wanted.binding, to: layer)
        }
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
        // By the chord it names, since an action can have more than one
        // (#4312).
        guard
            let row = Self.row(on: chord, layer: layer, snapshot, page)
        else { return .fail("no shortcut on \(chord)") }
        guard !row.isSequence else {
            return .fail(
                "\(chord) opens a key sequence; use shortcut.remove_sequence"
            )
        }
        return writeShortcuts(&snapshot, page) { $0.remove(row.id) }
    }

    /// Removes a whole key sequence by its leader (#3124), at that
    /// key's default reach.
    private func removeSequence(_ args: [JSONValue]) -> CommandResponse {
        guard let chord = Self.chord(args.first) else { return Self.noChord }
        guard let found = shortcutPage() else {
            return Self.noShortcutPage
        }
        var snapshot = found.0
        let page = found.1
        guard let layer = Self.defaultLayer(snapshot, page),
            let row = Self.row(on: chord, layer: layer, snapshot, page),
            row.isSequence
        else { return .fail("no key sequence on \(chord)") }
        return writeShortcuts(&snapshot, page) { $0.remove(row.id) }
    }

    /// The row `page` runs on `chord` in `layer`, matched by chord, not
    /// spelling.
    static func row(
        on chord: String,
        layer: String,
        _ snapshot: RuleReachSnapshot,
        _ page: String
    ) -> KeyBinding? {
        snapshot.keyLayers.rows(for: page).first {
            $0.layer == layer && $0.key != nil
                && sameChord($0.binding.combo, chord)
        }?.binding
    }

    /// Saves `change` as an edit of the live page, each row at its
    /// default reach: a removal goes as far as the row does.
    func writeShortcuts(
        _ snapshot: inout RuleReachSnapshot,
        _ page: String,
        _ change: (inout KeyPageDraft) -> Void
    ) -> CommandResponse {
        let layers = snapshot.storedKeyLayers(for: page)
        var draft = KeyPageDraft(
            profile: page,
            isLoaded: true,
            layers: layers,
            opened: layers,
            renames: .none
        )
        change(&draft)
        snapshot.encodeKeys(draft)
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
        in table: KeyRowTable,
        layer: String
    ) -> String? {
        let held = rows(of: table, layer: layer).filter {
            sameChord($0.combo, chord)
        }
        if let row = held.first(where: { !$0.isSequence }) {
            return "\(chord) runs \(row.lua); remove it first"
        }
        // A key sequence's leader holds its chord too (#1871, #3124).
        return held.isEmpty
            ? nil : "\(chord) opens a key sequence; remove it first"
    }

    /// Every row with an action `layer` holds in the base or any
    /// profile.
    static func rows(of table: KeyRowTable, layer: String) -> [KeyBinding] {
        (table.shared + table.profiles.flatMap { table.rows(for: $0) })
            .filter { $0.layer == layer && $0.key != nil }.map(\.binding)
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
        // string compare finds it.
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
