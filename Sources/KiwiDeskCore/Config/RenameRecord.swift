import Foundation

/// What a draft's renames wrote into its rules, gestures and shortcuts
/// (#4441, ▸ Ruling): each entry's text without any rename beside the
/// text the rename gave it. No reader matches an entry by its name, which
/// may stand for several Spaces by now. A text counts only while the
/// entry still has it, so an edit or an undo needs to clear nothing.
public struct RenameRecord: Equatable, Sendable {
    /// Where an entry has a name: a rule by its reach key, a gesture by
    /// its spelling and arm, a shortcut or a sequence's end by its id.
    public struct Place: Hashable, Sendable {
        public enum Family: Sendable {
            case rule, titledRule, gesture, shortcut
        }

        public var family: Family
        public var key: String
        public var arm: GestureDirection?

        public init(
            _ family: Family,
            _ key: String,
            arm: GestureDirection? = nil
        ) {
            self.family = family
            self.key = key
            self.arm = arm
        }

        init(_ row: KeyBinding) { self.init(.shortcut, row.id.uuidString) }
    }

    struct Text: Equatable, Sendable {
        var was: String
        var now: String
    }

    /// A shortcut a rename took off the page, as it was without one.
    struct Dropped: Equatable, Sendable {
        var layer: String
        var row: KeyBinding
    }

    private(set) var texts: [Place: Text] = [:]
    private(set) var dropped: [Dropped] = []
    /// The names of what is on the page now, for a text set by hand.
    private(set) var spaces = RenameLog<SpaceID>()
    private(set) var lineups = RenameLog<String>()
    /// Every name a rename took or gave.
    public private(set) var touchedSpaces: Set<SpaceID> = []
    private(set) var touchedLineups: Set<String> = []

    public init() {}

    /// A rename with no draft around it: `names` made of `before`'s rows
    /// what `after` has.
    init(_ names: PageRenames, from before: [KeyLayer], to after: [KeyLayer]) {
        touchedSpaces = Set(names.spaces.keys).union(names.spaces.values)
        touchedLineups = Set(names.lineups.keys).union(names.lineups.values)
        let now = Self.texts(after)
        for (place, was) in Self.texts(before) {
            guard let now = now[place], now != was else { continue }
            texts[place] = Text(was: was, now: now)
        }
    }

    public var isEmpty: Bool {
        touchedSpaces.isEmpty && touchedLineups.isEmpty
    }

    /// Logs that the page calls the Space `new` what it called `old`,
    /// which made `after` of `before`.
    public mutating func log(
        space old: SpaceID,
        to new: SpaceID,
        from before: GuiConfig,
        to after: GuiConfig
    ) {
        log(from: before, to: after) { record in
            // A name no Space has any more is free again.
            record.spaces = record.spaces.keeping(Set(before.spaces))
            record.spaces.log(from: old, to: new)
            record.touchedSpaces.formUnion([old, new])
        }
    }

    public mutating func log(
        lineup old: String,
        to new: String,
        from before: GuiConfig,
        to after: GuiConfig
    ) {
        log(from: before, to: after) { record in
            record.lineups = record.lineups.keeping(
                Set(before.lineups.map(\.name))
            )
            record.lineups.log(from: old, to: new)
            record.touchedLineups.formUnion([old, new])
        }
    }

    /// Every entry reads the same without the renames after one as ahead
    /// of it, one the rename left alone included: it may have had the new
    /// name already.
    private mutating func log(
        from before: GuiConfig,
        to after: GuiConfig,
        _ rename: (inout RenameRecord) -> Void
    ) {
        let had = Self.texts(before).map { place, text in
            (place, text, unrenamed(text, at: place))
        }
        let left = Set(after.layers.flatMap(\.bindings).map(\.id))
        for layer in before.layers {
            for row in layer.bindings where !left.contains(row.id) {
                dropped.removeAll { $0.row.id == row.id }
                dropped.append(
                    Dropped(layer: layer.name, row: unrenamed(row))
                )
            }
        }
        rename(&self)
        let now = Self.texts(after)
        for (place, text, was) in had {
            guard let now = now[place] else { continue }
            if now == text, read(now, at: place) == was {
                if texts[place]?.now != now { texts[place] = nil }
            } else {
                texts[place] = Text(was: was, now: now)
            }
        }
    }

    /// Files each entry under the place `moved` gives it, and a dropped
    /// row under the layer `layer` does.
    public mutating func move(
        layer: (String) -> String = { $0 },
        _ moved: (Place) -> Place
    ) {
        texts = Dictionary(texts.map { (moved($0.key), $0.value) }) { $1 }
        for at in dropped.indices {
            dropped[at].layer = layer(dropped[at].layer)
        }
    }

    /// This record on a page that has its renames taken back: nothing on
    /// it is renamed, and the files still have the old names.
    public var settled: RenameRecord {
        var record = RenameRecord()
        record.touchedSpaces = touchedSpaces
        record.touchedLineups = touchedLineups
        return record
    }
}

/// The one reading: an entry as it would be without any rename.
extension RenameRecord {
    func unrenamed(_ text: String, at place: Place) -> String {
        guard !isEmpty else { return text }
        if let known = texts[place], known.now == text { return known.was }
        return read(text, at: place)
    }

    /// `text` with the names the page's Spaces and lineups were opened
    /// with.
    private func read(_ text: String, at place: Place) -> String {
        switch place.family {
        case .rule, .titledRule:
            return spaces.storedName(of: SpaceID(text))?.raw ?? text
        case .gesture, .shortcut:
            return PageRenames(
                spaces: spaces.inverted.names,
                lineups: lineups.inverted.names
            ).renamed(text)
        }
    }

    public func unrenamed(_ space: SpaceID, at place: Place) -> SpaceID {
        SpaceID(unrenamed(space.raw, at: place))
    }

    /// `action`, the gesture `key` spells.
    public func unrenamed(_ action: GestureAction, at key: String)
        -> GestureAction
    {
        action.mappingArms { arm, lua in
            unrenamed(lua, at: Place(.gesture, key, arm: arm))
        }
    }

    /// `row`, a sequence's every end key included.
    public func unrenamed(_ row: KeyBinding) -> KeyBinding {
        row.mappingEndKeys { end in
            var end = end
            let lua = unrenamed(end.lua, at: Place(end))
            if let name = LineupLuaArg.target(of: end.lua),
                let was = LineupLuaArg.target(of: lua),
                end.label == LineupLuaArg.label(name)
            {
                end.label = LineupLuaArg.label(was)
            }
            end.lua = lua
            return end
        } ?? row
    }

    /// `page` as its edits without the renames would have left it, each
    /// row a rename took off it back in its layer; `switched` is the base
    /// the draft moved its shortcuts onto.
    public func unrenaming(_ page: GuiConfig, switched: ShortcutBase?)
        -> GuiConfig
    {
        var page = page
        page.appRules = page.appRules.reduce(into: [:]) {
            let place = Place(.rule, AppRuleOverride.bareKey($1.key))
            $0[$1.key] = unrenamed($1.value, at: place)
        }
        page.titledAppRules = page.titledAppRules.reduce(into: [:]) {
            let place = Place(
                .titledRule,
                AppTitleRule.normalizedRule($1.key)
            )
            $0[$1.key] = unrenamed($1.value, at: place)
        }
        page.gesture = page.gesture.mapLayers { layer, map in
            var map = map
            for (key, entry) in map.entries {
                guard case .bound(let action) = entry else { continue }
                let place = LayerGestureKey(layer, key).spelling
                map.entries[key] = .bound(unrenamed(action, at: place))
            }
            return map
        }
        let held = Set(page.layers.flatMap(\.bindings).map(\.id))
        for at in page.layers.indices {
            page.layers[at].bindings = page.layers[at].bindings.map(unrenamed)
            for gone in dropped
            where gone.layer == page.layers[at].name
                && !held.contains(gone.row.id) && !gone.row.combo.isEmpty
            {
                page.layers[at].bindings.append(
                    Self.moved(gone.row, switched, in: page.layers[at])
                )
            }
        }
        return page
    }

    /// `row` on the base its layer went to, unless its chord is taken
    /// there.
    private static func moved(
        _ row: KeyBinding,
        _ base: ShortcutBase?,
        in layer: KeyLayer
    ) -> KeyBinding {
        guard let moved = base?.rebased(row),
            !layer.bindings.contains(where: { $0.combo == moved.combo })
        else { return row }
        return moved
    }
}

/// The texts a rename can change, by place.
extension RenameRecord {
    private static func texts(_ page: GuiConfig) -> [Place: String] {
        var result = texts(page.layers)
        for (app, space) in page.appRules {
            let key = AppRuleOverride.bareKey(app)
            result[Place(.rule, key)] = space.raw
        }
        for (rule, space) in page.titledAppRules {
            let key = AppTitleRule.normalizedRule(rule)
            result[Place(.titledRule, key)] = space.raw
        }
        for (layer, map) in page.gesture.maps {
            for (key, entry) in map.entries {
                let spelling = LayerGestureKey(layer, key).spelling
                _ = entry.action?.mappingArms { arm, lua in
                    result[Place(.gesture, spelling, arm: arm)] = lua
                    return lua
                }
            }
        }
        return result
    }

    private static func texts(_ layers: [KeyLayer]) -> [Place: String] {
        var result: [Place: String] = [:]
        for row in layers.flatMap(\.bindings) {
            _ = row.mappingEndKeys { end in
                result[Place(end)] = end.lua
                return end
            }
        }
        return result
    }
}

extension RenameLog {
    /// The renames whose new name `held` still has.
    fileprivate func keeping(_ held: Set<Name>) -> RenameLog {
        RenameLog(names.filter { held.contains($0.value) })
    }
}
