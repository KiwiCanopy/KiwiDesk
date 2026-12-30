import Foundation

/// The key-at-a-time sequence verbs (#3174 ▸ Ruling), mirroring
/// Settings' Add Action: `set_sequence_key` writes one end key, making
/// the leader and any missing branch on the way; `name_sequence_key`
/// names a leader or branch and sets its icon; `remove_sequence_key`
/// removes one key with everything under it. An end key runs a
/// command built by `ShortcutCall`, never raw Lua, and each write
/// saves at once through `shortcut.set`'s door at its reach.
extension KiwiCore {
    func setSequenceKey(_ args: [JSONValue]) -> CommandResponse {
        guard let leader = Self.chord(args.first) else {
            return Self.noChord
        }
        guard let path = SequenceKeyEdit.path(args.dropFirst().first),
            !path.isEmpty
        else { return Self.noPath }
        if let refused = SequenceKeyEdit.admission(path, under: leader) {
            return .fail(refused.reason)
        }
        guard let name = args.dropFirst(2).first?.stringValue else {
            return .fail("expected a command")
        }
        let (given, layer) = Self.boundArguments(args.dropFirst(3))
        let lua: String
        switch ShortcutCall.lua(name, given) {
        case .failure(let refusal): return .fail(refusal.reason)
        case .success(let call): lua = call
        }
        // Stored as `shortcut.set` stores a row; Settings files its
        // kind and label on load (`KeybindingImportClassifier`).
        return editSequence(leader, in: layer, creating: true) { root in
            SequenceKeyEdit.adding(
                KeyBinding(lua: lua),
                at: path,
                in: root
            )
        }
    }

    func nameSequenceKey(_ args: [JSONValue]) -> CommandResponse {
        guard let leader = Self.chord(args.first) else {
            return Self.noChord
        }
        guard let path = SequenceKeyEdit.path(args.dropFirst().first)
        else { return Self.noPath }
        guard let name = args.dropFirst(2).first?.stringValue else {
            return .fail("expected a name")
        }
        // The CLI sends text only: its null leaves the icon alone.
        let symbol = args.dropFirst(3).first?.stringValue
            .flatMap { $0 == "null" ? nil : $0 }
        if let symbol, !symbol.isEmpty, !Self.iconIsSymbol(symbol) {
            return .fail("\(symbol) is not an SF Symbol name")
        }
        return editSequence(
            leader,
            in: args.dropFirst(4).first,
            creating: false
        ) { root in
            SequenceKeyEdit.updating(at: path, in: root) { node in
                guard node.isSequence else {
                    return SequenceKeyEdit.Refusal(
                        reason: "only a leader or a key that opens keys "
                            + "takes a name; "
                            + "\(SequenceKeyEdit.spelled(path)) runs a "
                            + "command"
                    )
                }
                node.label = name
                if let symbol { node.symbol = symbol }
                return nil
            }
        }
    }

    func removeSequenceKey(_ args: [JSONValue]) -> CommandResponse {
        guard let leader = Self.chord(args.first) else {
            return Self.noChord
        }
        guard let path = SequenceKeyEdit.path(args.dropFirst().first)
        else { return Self.noPath }
        guard !path.isEmpty else {
            return .fail(
                "expected a path of keys; shortcut.remove_sequence "
                    + "removes a whole sequence"
            )
        }
        return editSequence(
            leader,
            in: args.dropFirst(2).first,
            creating: false
        ) { root in
            SequenceKeyEdit.removing(at: path, from: root)
        }
    }

    /// Edits the sequence `leader` opens in the layer `named` names and
    /// saves it at its reach. With `creating`, a leader no sequence
    /// holds starts an empty one, once `setShortcut`'s checks find
    /// its chord free.
    private func editSequence(
        _ leader: String,
        in named: JSONValue?,
        creating: Bool,
        _ edit: (KeyBinding) -> Result<KeyBinding, SequenceKeyEdit.Refusal>
    ) -> CommandResponse {
        var snapshot: RuleReachSnapshot
        let page: String
        let layer: String
        switch shortcutLayer(named) {
        case .failure(let refusal): return .fail(refusal.reason)
        case .success(let found): (snapshot, page, layer) = found
        }
        let table = snapshot.keyLayers
        let root: KeyBinding
        if let held = Self.row(on: leader, layer: layer, snapshot, page),
            held.isSequence
        {
            root = held
        } else {
            guard creating else {
                return .fail("no key sequence on \(leader)")
            }
            if let taken = Self.chordTaken(leader, in: table, layer: layer) {
                return .fail(taken)
            }
            root = .sequence(combo: leader)
        }
        let tree: KeyBinding
        switch edit(root) {
        case .failure(let refusal): return .fail(refusal.reason)
        case .success(let edited): tree = edited
        }
        return writeShortcuts(&snapshot, page) {
            $0.replace(root.id, with: tree, in: layer)
        }
    }

    private static var noPath: CommandResponse {
        .fail("expected a path of keys such as w,h")
    }
}
