import Foundation

@testable import KiwiDeskCore

/// Shortcut files in memory: `gui.json`'s layers and each profile's
/// override, edited as a page is and read back as files are, with new
/// row ids.
struct KeyDesk {
    typealias Table = RuleReachTable<String>

    var base: [KeyLayer]
    var overrides: [(profile: String, override: KeyLayerOverride?)]
    /// The Spaces and lineups of each profile, for a rename (#4441).
    var names: [String: ProfileNames] = [:]

    static func layers(_ rows: [(chord: String, lua: String)]) -> [KeyLayer] {
        [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: rows.map { KeyBinding(combo: $0.chord, lua: $0.lua) }
            )
        ]
    }

    var snapshot: RuleReachSnapshot {
        let names = overrides.map(\.profile)
        func empty<V>(_ base: [String: V] = [:]) -> RuleReachTable<V> {
            RuleReachTable(base: base, entries: [:], profiles: names)
        }
        var stored: [String: KeyLayerOverride] = [:]
        var copies: [String: KeyLayerOverride] = [:]
        for (name, over) in overrides {
            stored[name] = over?.withoutCopies(of: base)
            if stored[name] != over { copies[name] = over }
        }
        var snapshot = RuleReachSnapshot(
            appRules: empty(),
            titledAppRules: empty(),
            floatRules: empty(),
            keyLayers: KeyRowTable(
                base: base,
                overrides: names.map { ($0, stored[$0]) }
            ),
            scrollGestures: empty(),
            storedScrollBase: ScrollGestureBase.defaults,
            gestures: empty(),
            storedGestureBase: LayerGestures(),
            gestureShortcutBase: GuiConfig().shortcutBase,
            spaceHistory: empty(),
            modeCycle: empty(),
            focusWrap: empty(),
            tileRules: empty(),
            floatAutomatically: empty(),
            storedTileBase: [],
            storedTileOverrides: [:],
            storedKeyBase: base,
            storedKeyOverrides: stored,
            storedAppBase: [:],
            storedTitledAppBase: [:],
            storedFloatBase: [],
            storedFloatOverrides: [:],
            unreadable: []
        )
        snapshot.fileKeyCopies = copies
        snapshot.profileNames = self.names
        return snapshot
    }

    /// `profile`'s page as it opens, with row ids of its own.
    func page(_ profile: String, isLoaded: Bool = true) -> KeyPageDraft {
        let layers = Self.fresh(snapshot.storedKeyLayers(for: profile))
        return KeyPageDraft(
            profile: profile,
            isLoaded: isLoaded,
            layers: layers,
            opened: layers,
            renames: .none
        )
    }

    /// Saves `page` and reads the files again. The files an edit does
    /// not reach stay as they are.
    @discardableResult
    mutating func save(_ page: KeyPageDraft) -> RuleReachSnapshot {
        var snapshot = snapshot
        snapshot.encodeKeys(page)
        let shared = snapshot.keyBase
        for at in overrides.indices {
            let name = overrides[at].profile
            if name == page.profile, !page.isLoaded {
                // A stored page's own Save (`overwriteProfile`).
                overrides[at].override = KeyLayerOverride.diff(
                    base: shared,
                    edited: snapshot.pageLayers(of: name) ?? page.layers,
                    leaving: snapshot.keysLeftOut(by: name)
                )
            } else if snapshot.keyOverrideMoved(name)
                || (name == page.profile && snapshot.loadedPageMoved)
            {
                overrides[at].override = snapshot.keyOverride(for: name)
            }
        }
        base = shared
        reread()
        return snapshot
    }

    private static func fresh(_ layers: [KeyLayer]) -> [KeyLayer] {
        layers.map { layer in
            var layer = layer
            for at in layer.bindings.indices {
                layer.bindings[at].id = UUID()
            }
            return layer
        }
    }

    private mutating func reread() {
        base = Self.fresh(base)
        for at in overrides.indices {
            guard let over = overrides[at].override else { continue }
            overrides[at].override?.layers = Self.fresh(over.layers)
        }
    }

    /// The layers `profile` runs, or the shared ones for nil.
    func layers(_ profile: String?) -> [KeyLayer] {
        overrides.first { $0.profile == profile }?.override?
            .resolved(onto: base) ?? base
    }

    /// The own rows of `profile`'s file and, with a dash, the shared
    /// ones it leaves out.
    func file(_ profile: String) -> [String] {
        let table = snapshot.keyLayers
        func name(_ row: KeyRow) -> String {
            "\(row.binding.combo) \(row.binding.lua)"
        }
        let left = table.marks[profile] ?? []
        return (table.own[profile] ?? []).map(name).sorted()
            + table.shared.filter { left.contains($0.id) }
            .map { "-" + name($0) }.sorted()
    }

    /// What it runs, as `chord lua`.
    func runs(_ profile: String?) -> Set<String> {
        Set(
            layers(profile).flatMap(\.bindings).map { "\($0.combo) \($0.lua)" }
        )
    }

    /// The chords `lua` runs on there.
    func chords(_ lua: String, _ profile: String?) -> Set<String> {
        Set(
            layers(profile).flatMap(\.bindings).filter { $0.lua == lua }
                .map(\.combo)
        )
    }
}

extension KeyPageDraft {
    /// The id of the page's row that runs `lua` on `chord`.
    func id(_ lua: String, _ chord: String) -> UUID? {
        layers.flatMap(\.bindings)
            .first { $0.lua == lua && $0.combo == chord }?.id
    }

    mutating func edit(_ id: UUID, _ change: (inout KeyBinding) -> Void) {
        for at in layers.indices {
            for row in layers[at].bindings.indices
            where layers[at].bindings[row].id == id {
                change(&layers[at].bindings[row])
            }
        }
    }

    mutating func drop(_ id: UUID, _ removal: RuleRemoval? = nil) {
        for at in layers.indices {
            layers[at].bindings.removeAll { $0.id == id }
        }
        removals[id] = removal
    }
}
