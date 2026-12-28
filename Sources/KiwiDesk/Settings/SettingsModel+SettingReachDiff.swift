import KiwiDeskCore

/// The save pill's reach rows for Tile rules and the settings a
/// profile holds one value of (#4381), beside the rules'
/// (`reachDiffRows`): a tick on one of these is an unsaved change
/// too, though the page's own value stays.
extension SettingsModel {
    func settingReachRows(
        _ stored: RuleReachSnapshot,
        _ encoded: RuleReachSnapshot,
        editing: String
    ) -> [SettingsDiffRow] {
        reachRows(
            .appRules(.tileRules),
            .tile,
            ReachValues(stored.tileRules),
            ReachValues(encoded.tileRules),
            editing: editing
        ) { _ in AutoFloatWords.tiles }
            + reachRows(
                .appRules(.floatAutomatically),
                .autoFloat,
                ReachValues(stored.floatAutomatically),
                ReachValues(encoded.floatAutomatically),
                editing: editing,
                name: { _ in
                    SettingsValueReadout.label(
                        for: .appRules(.floatAutomatically)
                    )
                },
                describe: AutoFloatWords.value
            )
            + reachRows(
                .shortcuts(.spaceHistory),
                .history,
                ReachValues(stored.spaceHistory),
                ReachValues(encoded.spaceHistory),
                editing: editing,
                name: { _ in SpaceHistoryWords.title },
                describe: SpaceHistoryWords.value
            )
            + reachRows(
                .shortcuts(.focusWrap),
                .wrap,
                ReachValues(stored.focusWrap),
                ReachValues(encoded.focusWrap),
                editing: editing,
                name: { _ in FocusWrapWords.title },
                describe: FocusWrapWords.value
            )
            + reachRows(
                .shortcuts(.modeCycle),
                .cycle,
                ReachValues(stored.modeCycle),
                ReachValues(encoded.modeCycle),
                editing: editing,
                name: { _ in LayoutCycleWords.title },
                describe: LayoutCycleWords.readout
            )
            + scrollReachRows(stored, encoded, editing: editing)
            + tilingReachRows(stored, encoded, editing: editing)
    }

    /// Each scroll field under its own census key.
    private func scrollReachRows(
        _ stored: RuleReachSnapshot,
        _ encoded: RuleReachSnapshot,
        editing: String
    ) -> [SettingsDiffRow] {
        ShortcutsKey.allCases.flatMap { key -> [SettingsDiffRow] in
            guard let field = ScrollGestureWords.field(of: key) else {
                return []
            }
            return reachRows(
                .shortcuts(key),
                .scroll,
                ReachValues(stored.scrollGestures),
                ReachValues(encoded.scrollGestures),
                editing: editing,
                only: [field.rawValue],
                name: { _ in ScrollGestureWords.label(field) },
                describe: ScrollGestureWords.value
            )
        }
    }

    /// The Tiling off rows: the start value and the two hide ticks.
    private func tilingReachRows(
        _ stored: RuleReachSnapshot,
        _ encoded: RuleReachSnapshot,
        editing: String
    ) -> [SettingsDiffRow] {
        BehaviourKey.allCases.flatMap { key -> [SettingsDiffRow] in
            guard let subject = SettingsValueReadout.tilingSubject(key)
            else { return [] }
            let starts = subject.family == .tilingStart
            return reachRows(
                .behaviour(key),
                subject.family,
                ReachValues(
                    starts ? stored.tilingStart : stored.tilingOffHides
                ),
                ReachValues(
                    starts ? encoded.tilingStart : encoded.tilingOffHides
                ),
                editing: editing,
                only: [subject.key],
                name: { _ in
                    SettingsValueReadout.label(for: .behaviour(key))
                },
                describe: TilingOffWords.onOff
            )
        }
    }
}
