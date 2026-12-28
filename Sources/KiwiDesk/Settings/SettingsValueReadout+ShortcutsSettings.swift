import KiwiDeskCore

/// The Shortcuts settings a profile holds one value of, each row
/// naming its checklist's subject (#4381).
extension SettingsValueReadout {
    static func shortcutsSettingRows(
        _ key: ShortcutsKey,
        _ census: SettingKey,
        old: GuiConfig,
        new: GuiConfig
    ) -> [SettingsDiffRow] {
        switch key {
        case .spaceHistory:
            return [
                .change(
                    census,
                    label: SpaceHistoryWords.title,
                    old: SpaceHistoryWords.value(old.spaceHistory),
                    new: SpaceHistoryWords.value(new.spaceHistory),
                    subject: ReachSubject(
                        family: .history,
                        key: RuleReachTable<SpaceHistoryKind>.spaceHistoryKey
                    )
                )
            ]
        case .focusWrap:
            return [
                .change(
                    census,
                    label: FocusWrapWords.title,
                    old: FocusWrapWords.value(old.focusWrap),
                    new: FocusWrapWords.value(new.focusWrap),
                    subject: ReachSubject(
                        family: .wrap,
                        key: RuleReachTable<FocusWrap>.focusWrapKey
                    )
                )
            ]
        case .modeCycle:
            return [
                .change(
                    census,
                    label: LayoutCycleWords.title,
                    old: LayoutCycleWords.readout(old.modeCycle),
                    new: LayoutCycleWords.readout(new.modeCycle),
                    subject: ReachSubject(
                        family: .cycle,
                        key: RuleReachTable<[LayoutMode]>.modeCycleKey
                    )
                )
            ]
        default:
            return []
        }
    }
}
