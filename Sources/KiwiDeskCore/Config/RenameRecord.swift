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
            case appRule, titledRule, gesture, shortcut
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

    /// The rules' and the gestures' half, and the shortcuts': a Save may
    /// land the first alone (#4441), so each has names of its own.
    var ruleHalf = Half()
    var keyHalf = Half()
    /// The shortcuts a rename took off the page.
    var dropped: [Dropped] = []
    /// Whether a Save landed the rules' half alone.
    private var rulesLanded = false
    /// The Space renames a Save stored while it was refused the rules,
    /// shortcuts and gestures (#4485), the files' name → the stored one.
    public private(set) var landedSpaces: [SpaceID: SpaceID] = [:]

    public init() {}

    /// A rename with no draft around it: `names` made of `before`'s rows
    /// what `after` has.
    init(_ names: PageRenames, from before: [KeyLayer], to after: [KeyLayer]) {
        keyHalf.touchedSpaces = Set(names.spaces.keys).union(
            names.spaces.values
        )
        keyHalf.touchedLineups = Set(names.lineups.keys)
            .union(names.lineups.values)
        let now = Self.texts(after)
        for (place, was) in Self.texts(before) {
            guard let now = now[place], now != was else { continue }
            keyHalf.texts[place] = Text(was: was, now: now)
        }
    }

    public var isEmpty: Bool { ruleHalf.isEmpty && keyHalf.isEmpty }

    /// Every name a rename took or gave; the shortcuts' half has the
    /// rules' too, as it starts over with it alone.
    public var touchedSpaces: Set<SpaceID> { keyHalf.touchedSpaces }
    var touchedLineups: Set<String> { keyHalf.touchedLineups }

    /// Logs that the page calls the Space `new` what it called `old`,
    /// which made `after` of `before`.
    public mutating func log(
        space old: SpaceID,
        to new: SpaceID,
        from before: GuiConfig,
        to after: GuiConfig
    ) {
        log(PageRenames(spaces: [old: new]), from: before, to: after) {
            // A name no Space has any more is free again.
            $0.spaces = $0.spaces.keeping(Set(before.spaces))
            $0.spaces.log(from: old, to: new)
            $0.fileSpaces.log(from: old, to: new)
            $0.touchedSpaces.formUnion([old, new])
        }
    }

    public mutating func log(
        lineup old: String,
        to new: String,
        from before: GuiConfig,
        to after: GuiConfig
    ) {
        log(PageRenames(lineups: [old: new]), from: before, to: after) {
            $0.lineups = $0.lineups.keeping(Set(before.lineups.map(\.name)))
            $0.lineups.log(from: old, to: new)
            $0.fileLineups.log(from: old, to: new)
            $0.touchedLineups.formUnion([old, new])
        }
    }

    private mutating func log(
        _ names: PageRenames,
        from before: GuiConfig,
        to after: GuiConfig,
        _ rename: (inout Half) -> Void
    ) {
        let had = Self.texts(before)
        let now = Self.texts(after)
        let keepers = drop(names, from: before, to: after)
        ruleHalf.log(
            had.filter { $0.key.family != .shortcut },
            to: now,
            rename
        )
        keyHalf.log(
            had.filter { $0.key.family == .shortcut },
            to: now,
            recording: keepers,
            rename
        )
    }

    /// Files each entry under the place `moved` gives it. One that moves
    /// wins over an old record there.
    public mutating func move(_ moved: (Place) -> Place) {
        ruleHalf.move(moved)
    }

    /// The one entry at `old` goes to `new`, every arm of a gesture with
    /// it, and what another entry left there goes.
    public mutating func move(_ old: Place, to new: Place) {
        guard old != new else { return }
        ruleHalf.texts = ruleHalf.texts.filter {
            $0.key.family != new.family || $0.key.key != new.key
        }
        ruleHalf.move {
            $0.family == old.family && $0.key == old.key
                ? Place(new.family, new.key, arm: $0.arm) : $0
        }
    }

    /// The files took the page's rules and gestures and not its
    /// shortcuts: the names the first have now are the files'.
    public mutating func landRules() {
        rulesLanded = rulesLanded || !ruleHalf.isEmpty
        ruleHalf = Half()
    }

    /// The profile took the page's Spaces and the files refused the rest:
    /// the names the Spaces have now are the saved ones.
    public mutating func landSpaces() {
        landedSpaces = keyHalf.fileSpaces.names
    }

    /// The files took the rest too: no name is ahead of them any more.
    public mutating func landFiles() {
        landedSpaces = [:]
    }

    /// The Spaces renamed since the rules landed, which is all a landed
    /// rule or gesture has left to follow; nil while none landed.
    public var spacesSinceLanding: [SpaceID: SpaceID]? {
        rulesLanded ? ruleHalf.spaces.names : nil
    }

    /// This record on a page that has its renames taken back: nothing on
    /// it is renamed, and the files still have the old names.
    public var settled: RenameRecord {
        var record = RenameRecord()
        record.ruleHalf = ruleHalf.settled
        record.keyHalf = keyHalf.settled
        return record
    }
}

/// The one reading: an entry as it would be without any rename.
extension RenameRecord {
    func unrenamed(_ text: String, at place: Place) -> String {
        half(place).unrenamed(text, at: place)
    }

    func half(_ place: Place) -> Half {
        place.family == .shortcut ? keyHalf : ruleHalf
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
            end.running(unrenamed(end.lua, at: Place(end)))
        } ?? row
    }

    /// `page` as its edits without the renames would have left it, each
    /// row a rename took off it back.
    public func unrenaming(_ page: GuiConfig) -> GuiConfig {
        let back = returning(to: page)
        var page = page
        page.appRules = page.appRules.reduce(into: [:]) {
            let place = Place(.appRule, AppRuleOverride.bareKey($1.key))
            $0[$1.key] = unrenamed($1.value, at: place)
        }
        page.titledAppRules = page.titledAppRules.reduce(into: [:]) {
            let place = Place(
                .titledRule,
                AppTitleRule.normalizedRule($1.key)
            )
            $0[$1.key] = unrenamed($1.value, at: place)
        }
        page.gesture = inFileNames(page.gesture)
        for at in page.layers.indices {
            page.layers[at].bindings = page.layers[at].bindings.map(unrenamed)
            page.layers[at].bindings += back[at]
        }
        return page
    }
}

/// The texts a rename can change, by place.
extension RenameRecord {
    static func texts(_ page: GuiConfig) -> [Place: String] {
        var result = texts(page.layers)
        for (app, space) in page.appRules {
            let key = AppRuleOverride.bareKey(app)
            result[Place(.appRule, key)] = space.raw
        }
        for (rule, space) in page.titledAppRules {
            let key = AppTitleRule.normalizedRule(rule)
            result[Place(.titledRule, key)] = space.raw
        }
        return result.merging(texts(page.gesture)) { $1 }
    }

    static func texts(_ gestures: LayerGestures) -> [Place: String] {
        var result: [Place: String] = [:]
        for (layer, map) in gestures.maps {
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

    static func texts(_ layers: [KeyLayer]) -> [Place: String] {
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
