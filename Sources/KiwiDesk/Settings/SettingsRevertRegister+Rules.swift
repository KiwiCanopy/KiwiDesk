import KiwiDeskCore

/// The rule families' writers (#792): a reverted rule takes the
/// reach the draft gave it along (#1393), read through the one
/// `RuleFamilyField` table and keyed as the family keys a subject.
extension SettingsRevertRegister {
    static let rules: [SettingKey: RevertWriter] = [
        .appRules(.appRules): RevertWriter.entry(
            \.appRules,
            key: { $0 }
        ).then { model, app in
            settle(model, .space, app.map(RuleFamily.space.key))
        },
        .appRules(.titledAppRules): RevertWriter.entry(
            \.titledAppRules,
            key: { $0 }
        ).then { model, rule in
            settle(model, .titledSpace, rule.map(RuleFamily.titledSpace.key))
        },
        .appRules(.floatRules): ruleList(\.floatRules, .float),
        .appRules(.floatRulesPattern): ruleList(\.floatRules, .float),
        .appRules(.tileRules): ruleList(\.tileRules, .tile),
        .appRules(.floatAutomatically): RevertWriter.leaf(
            \.floatAutomatically
        ).then { model, _ in settle(model, .autoFloat, nil) },
        // The tiling-off rows take their reach along (#3089).
        .behaviour(.tilingStart): RevertWriter.leaf(
            \.settings.tiling.start
        ).then { model, _ in settle(model, .tilingStart, nil) },
        .behaviour(.tilingOffHidesBorders): RevertWriter.leaf(
            \.settings.tiling.offHidesBorders
        ).then { model, _ in
            settle(
                model,
                .tilingOffHides,
                RuleReachTable<Bool>.offHidesBordersKey
            )
        },
        .behaviour(.tilingOffHidesBars): RevertWriter.leaf(
            \.settings.tiling.offHidesBars
        ).then { model, _ in
            settle(
                model,
                .tilingOffHides,
                RuleReachTable<Bool>.offHidesBarsKey
            )
        },
        .shortcuts(.layers): layers,
        .shortcuts(.layersIcon): layerIcon,
        .shortcuts(.shortcutBase): shortcutBase,
        .shortcuts(.spaceHistory): RevertWriter.leaf(
            \.spaceHistory
        ).then { model, _ in settle(model, .history, nil) },
        .shortcuts(.focusWrap): RevertWriter.leaf(
            \.focusWrap
        ).then { model, _ in settle(model, .wrap, nil) },
        .shortcuts(.modeCycle): RevertWriter.leaf(\.modeCycle)
            .then { model, _ in settle(model, .cycle, nil) },
        .shortcuts(.scrollLongSwipes): scroll(
            \.scrollGesture.longSwipes,
            .longSwipes
        ),
        // Every profile's, so it has no reach to settle (#3505).
        .shortcuts(.scrollStepLength): .leaf(
            \.scrollGesture.stepLength
        ),
        .shortcuts(.scrollNaturalTrackpad): scroll(
            \.scrollGesture.naturalTrackpad,
            .naturalTrackpad
        ),
        .shortcuts(.scrollNaturalMouse): scroll(
            \.scrollGesture.naturalMouse,
            .naturalMouse
        ),
        .shortcuts(.gestureBindings): gestureRow,
        .kiwishelf(.pocketEdge): pocketEdge,
        .kiwishelf(.pocketScreenEdge): pocketEdge,
        .kiwishelf(.pocketPosition): .leaf(
            \.settings.kiwishelf.pocketPosition
        ),
        .kiwishelf(.pocketVisibility): .leaf(
            \.settings.kiwishelf.pocketVisibility
        ),
    ]

    /// One app's rules back to the baseline, with the reach the
    /// draft gave them — a reach row's ↺, which reports the rule's
    /// effect on another profile (#1393).
    static func revertSubject(
        _ model: SettingsModel,
        _ family: RuleFamily,
        _ subject: String
    ) {
        let clean = model.diffBaseline
        var config = model.config
        switch family {
        case .space:
            let mine = { family.key($0) == subject }
            config.appRules = config.appRules.filter { !mine($0.key) }
                .merging(clean.appRules.filter { mine($0.key) }) { $1 }
        case .titledSpace:
            let mine = { family.key($0) == subject }
            config.titledAppRules = config.titledAppRules
                .filter { !mine($0.key) }
                .merging(clean.titledAppRules.filter { mine($0.key) }) {
                    $1
                }
        case .float:
            config.floatRules = merged(
                config.floatRules,
                clean.floatRules,
                family,
                subject
            )
        case .tile:
            config.tileRules = merged(
                config.tileRules,
                clean.tileRules,
                family,
                subject
            )
        case .gesture:
            // On the draft's base and layer names (#3444, #4510).
            let saved = model.savedGestures()
            if let key = LayerGestureKey(spelling: subject) {
                config.gesture[key.layer][key.key] =
                    saved[key.layer][key.key]
            }
        case .key, .scroll, .history, .wrap, .cycle, .autoFloat,
            .tilingStart, .tilingOffHides:
            assertionFailure("\(family) goes back through its writer")
        }
        model.config = config
        settle(model, family, subject)
    }

    /// A rule list's rows, the entry's app reach settling with it.
    private static func ruleList(
        _ path: WritableKeyPath<GuiConfig, [String]>,
        _ family: RuleFamily
    ) -> RevertWriter {
        RevertWriter.list(path).then { model, instance in
            let entry = instance.flatMap(ListEntryInstance.init(parsing:))
            settle(
                model,
                family,
                entry.map { family.subject(ofRule: $0.entry) }
            )
        }
    }

    /// The pocket's edge and its per-screen map go back as one
    /// pair, as a bar's do (#3376); the Position master's too.
    static let pocketEdge = RevertWriter.all([
        .leaf(\.settings.kiwishelf.pocketEdge),
        .leaf(\.settings.kiwishelf.pocketEdgeOverride),
    ])

    /// The shortcut layers whole, with the Desktop base drafted
    /// beside them (#1870) and every key reach and layer edit, as
    /// `copyRuleHalf` pairs them: the way back of a "Layers edited"
    /// row, which names no binding or layer. A binding's or a
    /// layer's own row reverts through its own case (#2412).
    private static let layers = RevertWriter.all([
        // Ahead of the layers, whose edits it reads (#4510).
        RevertWriter(paths: []) { model, _ in
            // The gestures go back to the saved base's keys with it.
            if model.config.shortcutBase != model.diffBaseline.shortcutBase {
                shortcutBase.apply(model, nil)
            }
            for (page, edit) in model.reachEdits.layers {
                model.turnOffGestures(toAdded: page, stored: edit.stored)
            }
            model.config.gesture = model.gesturesWithoutLayerEdits()
            LayerGesturePicks.renamed(
                &model.reachEdits,
                model.reachEdits.layers.compactMapValues(\.stored)
            )
        },
        // The lens edits stay, so their names do (#4581).
        RevertWriter(paths: ["config.layers"]) { model, _ in
            let saved = model.diffBaseline.layers
            model.config.layers =
                model.reachEdits.lenses?.drafted(saved) ?? saved
        },
        .leaf(\.shortcutBase),
    ]).then { model, _ in
        model.reachEdits.reach[.key] = nil
        model.reachEdits.removal[.key] = nil
        model.reachEdits.releasedKeys = []
        model.reachEdits.layers = [:]
        model.reachEdits.deletedLayers = [:]
    }.grouped()

    /// One layer's icon, named by its row; every layer's for a row
    /// naming none.
    private static let layerIcon = RevertWriter(
        paths: ["config.layers[].icon"]
    ) { model, instance in
        let clean = model.diffBaseline.layers
        for at in model.config.layers.indices {
            let name = model.config.layers[at].name
            guard instance == nil || instance == name,
                let saved = clean.first(where: { $0.name == name })
            else { continue }
            model.config.layers[at].icon = saved.icon
        }
    }

    /// The shortcut base back: every row moves back as the switch
    /// moves it, a row added on the staged base included, and a row
    /// that is then a saved row in all but spelling takes the saved
    /// spelling, so the switch's own rows leave the list (#2460).
    private static let shortcutBase = RevertWriter(
        paths: ["config.shortcutBase"]
    ) { model, _ in
        let clean = model.diffBaseline
        // Gestures the user left as the switch moved them go back
        // to the saved map whole, a pinned seed included (#3444).
        let gesturesUntouched =
            model.config.gesture == model.savedGestures()
        model.setShortcutBase(clean.shortcutBase)
        if gesturesUntouched { model.config.gesture = model.savedGestures() }
        for at in model.config.layers.indices {
            let saved = model.savedLayerName(model.config.layers[at].name)
            let was = clean.layers.first { $0.name == saved }?.bindings ?? []
            model.config.layers[at].bindings =
                model.config.layers[at].bindings.map { row in
                    guard let back = was.first(where: { sameRow($0, row) })
                    else { return row }
                    // A sequence keeps its tree; only its leader's
                    // spelling goes back (#1871).
                    guard row.isSequence else { return back }
                    var kept = row
                    kept.combo = back.combo
                    return kept
                }
        }
    }

    /// Whether two rows run one action on one chord, however each
    /// spells it.
    private static func sameRow(_ a: KeyBinding, _ b: KeyBinding) -> Bool {
        guard a.lua == b.lua else { return false }
        return a.combo == b.combo
            || (KeyCombo.parse(a.combo).map { $0 == KeyCombo.parse(b.combo) }
                ?? false)
    }

    private static func scroll<V>(
        _ path: WritableKeyPath<GuiConfig, V>,
        _ field: ScrollGestureField
    ) -> RevertWriter {
        RevertWriter.leaf(path).then { model, _ in
            settle(model, .scroll, field.rawValue)
        }
    }

    /// A family's reach goes where its rules are the baseline's
    /// again: one subject's, or the whole family's.
    static func settle(
        _ model: SettingsModel,
        _ family: RuleFamily,
        _ subject: String?
    ) {
        var clean = model.diffBaseline
        if family == .gesture { clean.gesture = model.savedGestures() }
        guard let subject else {
            guard
                RuleFamilyField.of(family)?.same(
                    model.config,
                    clean
                ) == true
            else { return }
            model.forgetReach(family)
            return
        }
        guard
            rules(of: subject, family, in: model.config)
                == rules(of: subject, family, in: clean)
        else { return }
        model.forgetReach(family, subject)
    }

    /// One subject's rules in `config`, comparable across configs.
    private static func rules(
        of subject: String,
        _ family: RuleFamily,
        in config: GuiConfig
    ) -> [String] {
        switch family {
        case .space:
            return config.appRules.filter { family.key($0.key) == subject }
                .map { $0.key + "=" + $0.value.raw }.sorted()
        case .titledSpace:
            return config.titledAppRules
                .filter { family.key($0.key) == subject }
                .map { $0.key + "=" + $0.value.raw }.sorted()
        case .float:
            return config.floatRules.filter {
                family.subject(ofRule: $0) == subject
            }
        case .tile:
            return config.tileRules.filter {
                family.subject(ofRule: $0) == subject
            }
        case .gesture:
            let entry = LayerGestureKey(spelling: subject).flatMap {
                config.gesture[$0.layer][$0.key]
            }
            return [entry.map { "\($0)" } ?? "follows"]
        case .tilingOffHides:
            let toggle = config.settings.tiling
            let value =
                subject == RuleReachTable<Bool>.offHidesBordersKey
                ? toggle.offHidesBorders : toggle.offHidesBars
            return [value.map { "\($0)" } ?? "follows"]
        case .scroll:
            let field = ScrollGestureField(rawValue: subject)
            return field.map { ["\($0.value(in: config.scrollGesture))"] }
                ?? []
        case .history: return ["\(config.spaceHistory)"]
        case .wrap: return ["\(config.focusWrap)"]
        case .cycle: return config.modeCycle.map { "\($0)" }
        case .autoFloat: return ["\(config.floatAutomatically)"]
        case .tilingStart:
            return [config.settings.tiling.start.map { "\($0)" } ?? "follows"]
        case .key:
            assertionFailure("a shortcut settles in `revertBinding`")
            return []
        }
    }

    /// `draft` with the subject's rules swapped for `clean`'s, at
    /// the place the first of them held.
    private static func merged(
        _ draft: [String],
        _ clean: [String],
        _ family: RuleFamily,
        _ subject: String
    ) -> [String] {
        let mine = { family.subject(ofRule: $0) == subject }
        let at = draft.firstIndex(where: mine)
        var rules = draft.filter { !mine($0) }
        let place = min(at ?? rules.count, rules.count)
        rules.insert(contentsOf: clean.filter(mine), at: place)
        return rules
    }
}
