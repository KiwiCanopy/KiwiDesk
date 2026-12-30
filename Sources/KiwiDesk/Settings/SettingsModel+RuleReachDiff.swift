import KiwiDeskCore

/// The save pill's rows for what a checklist reached (#1393):
/// every OTHER profile whose rule changes, read by comparing what
/// it resolves before and after, and the shared rule appearing or
/// leaving. The edited profile's own change is already a config
/// row (`SettingsValueReadout`).
extension SettingsModel {
    func reachDiffRows() -> [SettingsDiffRow] {
        // The layered snapshot is what the row edits encoded against:
        // a layer edit is the layer rows' (#2022), never a row's.
        // The lenses are app-wide and need no page (#2103), nor does a
        // shared layer's rename or delete (#4371).
        let pageless = layerDiffRows() + lensDiffRows()
        // A Space's rename is its own row's (#4435).
        guard let stored = reachBaseline, let encoded = encodedReach,
            let editing = reachProfile
        else { return pageless }
        return pageless
            + reachRows(
                .appRules(.appRules),
                .space,
                ReachValues(stored.appRules),
                ReachValues(encoded.appRules),
                editing: editing
            ) { $0.raw }
            + reachRows(
                .appRules(.titledAppRules),
                .titledSpace,
                ReachValues(stored.titledAppRules),
                ReachValues(encoded.titledAppRules),
                editing: editing
            ) { $0.raw }
            + reachRows(
                .appRules(.floatRules),
                .float,
                ReachValues(stored.floatRules),
                ReachValues(encoded.floatRules),
                editing: editing,
                describe: Self.floatWords
            )
            + reachRows(
                .shortcuts(.layers),
                .key,
                ReachValues(stored.keyLayers),
                ReachValues(encoded.keyLayers),
                editing: editing,
                // A key sequence's edit has no ↺ of its own (#1871),
                // so its reach has none either (#3124).
                revertable: { !RuleReachTable<String>.isSequenceKey($0) },
                explained: explainedBySwitch,
                name: { keyName($0, in: encoded.keyLayers, stored.keyLayers) },
                describe: Self.keyValueWords
            )
            + reachRows(
                .shortcuts(.gestureBindings),
                .gesture,
                ReachValues(stored.gestures),
                ReachValues(encoded.gestures),
                editing: editing,
                name: Self.gestureName
            ) { GestureListWords.value($0) }
            + settingReachRows(stored, encoded, editing: editing)
    }

    /// A gesture key's row name in the reach rows (#3225).
    static func gestureName(_ spelling: String) -> String {
        LayerGestureKey(spelling: spelling).map {
            SettingsValueReadout.rowName($0.key, layer: $0.layer)
        }
            ?? spelling
    }

    /// A shortcut another profile reached moved by the base switch
    /// (#2460): the switch's own row narrates it, as the page's own
    /// moved rows are (`SettingsValueReadout.shortcutsLayerRows`).
    private func explainedBySwitch(_ old: String?, _ new: String?) -> Bool {
        cleanConfig.shortcutBase != config.shortcutBase
            && ShortcutBaseSwitch.explains(
                old: old,
                new: new,
                onto: config.shortcutBase
            )
    }

    /// A float rule set in the Float menu's own words.
    static func floatWords(_ rules: [String]) -> String {
        rules.contains { !FloatFacet.isTitled($0) }
            ? AppRuleScopeWords.all
            : L("app_rules.float.scope.titled.resting", "Windows titled")
    }

    /// One family's rows under `key`; `only` keeps them to the
    /// subjects that key names, where a family spans several.
    func reachRows<V>(
        _ key: SettingKey,
        _ family: RuleFamily,
        _ stored: ReachValues<V>,
        _ encoded: ReachValues<V>,
        editing: String,
        only: Set<String>? = nil,
        revertable: (String) -> Bool = { _ in true },
        explained: (V?, V?) -> Bool = { _, _ in false },
        name: (String) -> String = {
            KeybindingCatalog.displayName(forBundleID: $0)
        },
        describe: (V) -> String
    ) -> [SettingsDiffRow] {
        let apps = only ?? stored.keys.union(encoded.keys)
        let loaded = reachLoaded
        let none = L("app_rules.reach.diff.none", "No rule")
        func words(_ values: [V]) -> String {
            values.isEmpty
                ? none : values.map(describe).joined(separator: ", ")
        }
        var result: [SettingsDiffRow] = []
        for app in apps.sorted() {
            let name = name(app)
            let subject = ReachSubject(family: family, key: app)
            let own = (
                old: stored.held(app, editing),
                new: encoded.held(app, editing)
            )
            var appRows: [SettingsDiffRow] = []
            // Profiles that changed alike are one row (owner
            // 2026-10-18); the loaded one keeps its own, since it
            // applies at once.
            var groups: [(old: [V], new: [V], profiles: [String])] = []
            for profile in encoded.profiles where profile != editing {
                let old = stored.held(app, profile)
                let new = encoded.held(app, profile)
                guard old != new, !allExplained(old, new, by: explained)
                else { continue }
                guard profile != loaded else {
                    appRows.append(
                        .change(
                            key,
                            instance: "reach.\(profile).\(app)",
                            label: loadedLabel(profile, name),
                            old: words(old),
                            new: words(new)
                        )
                    )
                    continue
                }
                if let at = groups.firstIndex(where: {
                    $0.old == old && $0.new == new
                }) {
                    groups[at].profiles.append(profile)
                } else {
                    groups.append((old, new, [profile]))
                }
            }
            let largestFirst = groups.enumerated().sorted {
                ($1.element.profiles.count, $0.offset)
                    < ($0.element.profiles.count, $1.offset)
            }
            for (_, group) in largestFirst {
                var row = SettingsDiffRow.change(
                    key,
                    instance: "reach.\(group.profiles[0]).\(app)",
                    label: L(
                        "app_rules.reach.diff.group",
                        "%1$@ · %2$@",
                        name,
                        RuleReachWords.group(group.profiles)
                    ),
                    old: words(group.old),
                    new: words(group.new)
                )
                row.subject = subject
                if own.old != own.new, group.old == own.old,
                    group.new == own.new
                {
                    row.reach = foldWords(
                        [editing] + group.profiles,
                        of: encoded.profiles,
                        shared: encoded.shared[app] != nil
                            && encoded.shared[app] == own.new
                    )
                }
                appRows.append(row)
            }
            let wasShared = stored.shared[app] != nil
            let isShared = encoded.shared[app] != nil
            // The base's value moved and no profile's did: "All
            // profiles" ticked where each holds its own (#4381).
            let baseAlone =
                appRows.isEmpty && own.old == own.new
                && stored.shared[app] != encoded.shared[app]
                && !allExplained(
                    stored.shared[app] ?? [],
                    encoded.shared[app] ?? [],
                    by: explained
                )
            if wasShared != isShared || baseAlone {
                appRows.append(
                    .note(
                        key,
                        instance: "reach.new.\(app)",
                        label: name,
                        note: Self.newProfilesNote(family, isShared)
                    )
                )
            }
            // The app's rule and its reach go back as one (#792).
            for var row in appRows {
                row.revert = revertable(app) ? .ruleReach(app: app) : .none
                result.append(row)
            }
        }
        return result
    }

    /// Whether every value that moved is `explained`.
    private func allExplained<V: Equatable>(
        _ old: [V],
        _ new: [V],
        by explained: (V?, V?) -> Bool
    ) -> Bool {
        guard old.count == new.count else {
            return old.count < 2 && new.count < 2
                && explained(old.first, new.first)
        }
        return zip(old, new).allSatisfy { $0 == $1 || explained($0, $1) }
    }

    private func loadedLabel(_ profile: String, _ app: String) -> String {
        L(
            "app_rules.reach.diff.label_loaded",
            "%1$@ (loaded, applies at once) · %2$@",
            profile,
            app
        )
    }

    /// The reach column's words for `profiles`, in the table's
    /// order: "All profiles" only for a SHARED rule, which a
    /// profile made later gets too, else the ladder past one.
    func foldWords(
        _ profiles: [String],
        of all: [String],
        shared: Bool
    ) -> String {
        let reached = all.filter(profiles.contains)
        return shared && reached.count == all.count
            ? RuleReachWords.allProfiles
            : RuleReachWords.group(reached)
    }
}

extension SettingsModel {
    /// Whether new profiles get an entry the base gained or lost,
    /// named by what the entry is (owner eyeball, 2026-10-20).
    static func newProfilesNote(_ family: RuleFamily, _ gets: Bool) -> String {
        switch (family, gets) {
        case (.space, true), (.titledSpace, true), (.float, true),
            (.tile, true):
            L(
                "app_rules.reach.diff.new_profiles_get",
                "New profiles get this rule"
            )
        case (.space, false), (.titledSpace, false), (.float, false),
            (.tile, false):
            L(
                "app_rules.reach.diff.new_profiles_lose",
                "New profiles won't get this rule"
            )
        case (.gesture, true):
            L(
                "app_rules.reach.diff.new_profiles_get.gesture",
                "New profiles get this gesture"
            )
        case (.gesture, false):
            L(
                "app_rules.reach.diff.new_profiles_lose.gesture",
                "New profiles won't get this gesture"
            )
        case (.key, true):
            L(
                "app_rules.reach.diff.new_profiles_get.shortcut",
                "New profiles get this shortcut"
            )
        case (.key, false):
            L(
                "app_rules.reach.diff.new_profiles_lose.shortcut",
                "New profiles won't get this shortcut"
            )
        case (.scroll, true), (.history, true), (.wrap, true),
            (.cycle, true), (.autoFloat, true), (.tilingStart, true),
            (.tilingOffHides, true):
            L(
                "app_rules.reach.diff.new_profiles_get.setting",
                "New profiles get this setting"
            )
        case (.scroll, false), (.history, false), (.wrap, false),
            (.cycle, false), (.autoFloat, false), (.tilingStart, false),
            (.tilingOffHides, false):
            L(
                "app_rules.reach.diff.new_profiles_lose.setting",
                "New profiles won't get this setting"
            )
        }
    }
}

extension SettingsModel {
    /// A shortcut key's name in the reach rows and checklists: its
    /// row's in the first of `tables` that has one, or a key sequence's
    /// (#3124).
    func keyName(_ key: String, in tables: KeyRowTable...) -> String {
        guard let row = tables.lazy.compactMap({ $0.row(for: key) }).first
        else {
            return RuleReachTable<String>.leader(of: key)
                .map(ShortcutsReferenceBuilder.glyphs)
                ?? RuleReachTable<String>.keyParts(key).lua
        }
        return KeybindingCatalog.localizedName(of: row, config: config)
    }

    /// A shortcut key's value in words: its chord, a key sequence's
    /// leader (#3124).
    static func keyValueWords(_ value: String) -> String {
        let chord =
            RuleReachTable<String>.sequenceTree(value)?.combo ?? value
        return ShortcutsReferenceBuilder.glyphs(chord)
    }
}
