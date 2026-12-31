import Foundation

extension KeepFamily {
    /// Every value a profile may own, but the shortcuts, which their
    /// own verbs save at once, and the tiling toggle's, which sit in
    /// `settings` and `app_wide` (`KeepTilingBase`).
    static let all: [KeepFamily] = [
        appRules, titledAppRules,
        rules(KeepRoot.floatRules, table: "floatRules", { \.floatRules }) {
            $0.eventLoop.floatRules.rawRules
        },
        rules(KeepRoot.tileRules, table: "tileRules", { \.tileRules }) {
            $0.eventLoop.floatRules.guess.tileRules
        },
        floatAutomatically, focusWrap, modeCycle, spaceHistory,
        scrollGesture, gestures,
    ]

    private static let appRules = values(
        KeepRoot.appRules,
        table: "appRules",
        { \.appRules },
        keys: .each(),
        coding: .space,
        hasShared: false
    ) {
        .appRules(
            base: $0.state.appRules,
            overrides: [(livePage, nil)]
        )
    }

    private static let titledAppRules = values(
        KeepRoot.titledAppRules,
        table: "titledAppRules",
        { \.titledAppRules },
        keys: .each(AppTitleRule.normalizedRule),
        coding: .space,
        hasShared: false
    ) {
        .titledAppRules(
            base: $0.state.titledAppRules.rawRules,
            overrides: [(livePage, nil)]
        )
    }

    private static let floatAutomatically = values(
        KeepRoot.floatAutomatically,
        table: "floatAutomatically",
        { \.floatAutomatically },
        keys: .one(RuleReachTable<Bool>.floatAutomaticallyKey),
        coding: .stored
    ) {
        .floatAutomatically(
            base: $0.globalRuleBase.floatAutomatically,
            overrides: [(livePage, $0.globalRuleBase.liveFloatAutomatically)]
        )
    }

    private static let focusWrap = values(
        KeepRoot.focusWrap,
        table: "focusWrap",
        { \.focusWrap },
        keys: .one(RuleReachTable<FocusWrap>.focusWrapKey),
        coding: .stored
    ) {
        .focusWrap(
            base: $0.focusWrap.base,
            overrides: [(livePage, $0.focusWrap.profileOverride)]
        )
    }

    private static let modeCycle = values(
        KeepRoot.modeCycle,
        table: "modeCycle",
        { \.modeCycle },
        keys: .one(RuleReachTable<[LayoutMode]>.modeCycleKey),
        coding: .stored
    ) {
        .modeCycle(
            base: $0.modeCycle.base,
            overrides: [(livePage, $0.modeCycle.profileOverride)]
        )
    }

    private static let spaceHistory = values(
        KeepRoot.spaceHistory,
        table: "spaceHistory",
        { \.spaceHistory },
        keys: .one(RuleReachTable<SpaceHistoryKind>.spaceHistoryKey),
        coding: .stored
    ) {
        .spaceHistory(
            base: $0.spaceHistory.base,
            overrides: [(livePage, $0.spaceHistory.profileOverride)]
        )
    }

    private static let gestures = values(
        KeepRoot.gesture,
        table: "gestures",
        { \.gestures },
        keys: .gestures,
        coding: .stored
    ) {
        .gestures(
            base: $0.mouse.gestures.base,
            overrides: [(livePage, $0.mouse.gestures.profileOverride)],
            shortcutBase: $0.mouse.gestures.shortcutBase
        )
    }

    /// The step length's key, which only the shared value holds
    /// (#3505).
    static let stepLength = "step_length"

    /// A scroll gesture base's fields as the document holds them.
    static func fields(of base: ScrollGestureBase) -> JSONValue {
        let coding = KeepCoding<ScrollGestureValue>.scrollGesture
        return .object(base.fields.compactMapValues(coding.json))
    }

    /// The scroll gestures' table, and the step length beside it.
    private static let scrollGesture: KeepFamily = {
        var family = values(
            KeepRoot.scrollGesture,
            table: "scrollGestures",
            { \.scrollGestures },
            keys: .each(),
            coding: .scrollGesture
        ) {
            .scrollGestures(
                base: $0.mouse.scroll.base,
                overrides: [(livePage, $0.mouse.scroll.profileOverride)]
            )
        }
        let (live, stored, write) = (family.live, family.stored, family.write)
        let reached = family.reached
        family.live = { core in
            live(core).adding(stepLength: core.mouse.scroll.base.stepLength)
        }
        family.stored = { snapshot, page in
            stored(snapshot, page).adding(
                stepLength: snapshot.keptStepLength
                    ?? snapshot.storedScrollBase.stepLength
            )
        }
        family.write = { snapshot, edits, page in
            for edit in edits where edit.path == [stepLength] {
                if let length = edit.value?.numberValue {
                    snapshot.keptStepLength = length
                }
            }
            write(&snapshot, edits.filter { $0.path != [stepLength] }, page)
        }
        family.reached = { before, after, edits in
            // No profile has its own, so a moved length reaches all.
            if edits.contains(where: { $0.path == [stepLength] }),
                let length = after.keptStepLength,
                length != before.storedScrollBase.stepLength
            {
                return after.scrollGestures.profiles
            }
            return reached(before, after, edits)
        }
        return family
    }()
}

extension KeepSides {
    fileprivate func adding(stepLength: Double) -> KeepSides {
        var sides = self
        sides.shared = KeepPointer.setting(
            .number(stepLength),
            at: [KeepFamily.stepLength],
            in: shared ?? .object([:])
        )
        return sides
    }
}

extension KeepCoding where Value == SpaceID {
    fileprivate static var space: Self {
        Self(
            json: { .string($0.raw) },
            value: { json, _ in json.stringValue.map { SpaceID($0) } }
        )
    }
}

extension KeepCoding where Value == ScrollGestureValue {
    /// Read back by the field, since `true` is either kind of value.
    fileprivate static var scrollGesture: Self {
        let natural = KeepCoding<NaturalScrolling>.stored
        return Self(
            json: {
                switch $0 {
                case .flag(let on): return .bool(on)
                case .natural(let value): return natural.json(value)
                }
            },
            value: { json, key in
                switch ScrollGestureField(rawValue: key) {
                case .naturalTrackpad, .naturalMouse:
                    return natural.value(json, key).map { .natural($0) }
                case .longSwipes: return json.boolValue.map { .flag($0) }
                case nil: return nil
                }
            }
        )
    }
}

/// The tiling toggle's shared values (#3089), which `gui.json` holds
/// in its app-wide `tiling` group; a profile's own are `settings`
/// leaves.
enum KeepTilingBase: String, CaseIterable, Sendable {
    case start = "start_global"
    case offHidesBorders = "off_hides_borders"
    case offHidesBars = "off_hides_bars"

    static let group = [KeepRoot.appWide, "tiling"]

    init?(path: [String]) {
        guard path.count == 3, path.starts(with: Self.group) else {
            return nil
        }
        self.init(rawValue: path[2])
    }

    private var key: String {
        typealias Table = RuleReachTable<Bool>
        switch self {
        case .start: return Table.tilingStartKey
        case .offHidesBorders: return Table.offHidesBordersKey
        case .offHidesBars: return Table.offHidesBarsKey
        }
    }

    private var table: WritableKeyPath<RuleReachSnapshot, RuleReachTable<Bool>>
    {
        self == .start ? \.tilingStart : \.tilingOffHides
    }

    func read(_ snapshot: RuleReachSnapshot) -> Bool {
        snapshot[keyPath: table].base[key] ?? false
    }

    func write(_ value: Bool, into snapshot: inout RuleReachSnapshot) {
        snapshot[keyPath: table].setShared(key, value)
    }

    func standing(_ snapshot: RuleReachSnapshot, _ page: String)
        -> ReachStanding?
    {
        snapshot[keyPath: table].standing(key, editing: page)
    }

    func pick(
        _ reach: RuleReach,
        in snapshot: inout RuleReachSnapshot,
        editing page: String
    ) {
        snapshot[keyPath: table].pick(key, reach, editing: page)
    }

    /// `page`'s own value as its file holds it.
    func own(_ snapshot: RuleReachSnapshot, _ page: String) -> Bool? {
        snapshot[keyPath: table].tilingOwn(key, for: page)
    }

    /// The running shared value, and the live profile's own.
    @MainActor
    func live(_ core: KiwiCore) -> (shared: Bool, own: Bool?) {
        let own = core.tiler.settings.tiling
        switch self {
        case .start: return (core.appWide.tilingStartGlobal, own.start)
        case .offHidesBorders:
            return (core.appWide.tilingOffHidesBorders, own.offHidesBorders)
        case .offHidesBars:
            return (core.appWide.tilingOffHidesBars, own.offHidesBars)
        }
    }

    /// The profiles the write from `before` to `after` changed.
    func reached(
        from before: RuleReachSnapshot,
        to after: RuleReachSnapshot
    ) -> [String] {
        after[keyPath: table].profilesChanged(
            from: before[keyPath: table],
            keys: [key]
        )
    }
}
