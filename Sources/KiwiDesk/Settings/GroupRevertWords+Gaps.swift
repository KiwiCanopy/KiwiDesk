import KiwiDeskCore

/// The question a gap group's choice asks before its ↺ takes the
/// group's listed numbers back too (#4608). Nil for any other row.
extension GroupRevertWords {
    private static func gap(_ row: SettingsDiffRow) -> GapGroup? {
        GapGroup.allCases.first { $0.borderKey == row.key }
    }

    static func gapButton(for row: SettingsDiffRow) -> String? {
        switch gap(row) {
        case .outer?: L("diff.revert.gaps.outer", "Revert the outer gap")
        case .inner?: L("diff.revert.gaps.inner", "Revert the inner gap")
        case nil: nil
        }
    }

    static func gapTitle(for row: SettingsDiffRow) -> String? {
        switch gap(row) {
        case .outer?:
            L("diff.revert.gaps.outer.title", "Revert the outer gap?")
        case .inner?:
            L("diff.revert.gaps.inner.title", "Revert the inner gap?")
        case nil: nil
        }
    }

    static func gapMessage(for row: SettingsDiffRow) -> String? {
        guard gap(row) != nil else { return nil }
        return L(
            "diff.revert.gaps.message",
            "This puts “%1$@” back as it was saved, with all of this "
                + "gap’s numbers.",
            L("gaps.border_width", "Focus border width")
        )
    }

    static func gapConfirm(for row: SettingsDiffRow) -> String? {
        guard gap(row) != nil else { return nil }
        return L("diff.revert.gaps.confirm", "Revert Gap")
    }
}
