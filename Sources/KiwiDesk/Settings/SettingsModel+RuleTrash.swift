import KiwiDeskCore

/// Whom a row's trash takes its rule from: the profiles its label
/// names (#4393, #4418).
extension SettingsModel {
    /// `removal` for the profiles the trash's label named: the ticked
    /// ones (#4393, #4418), or those a rename left it (#4441).
    func named(
        _ removal: RuleRemoval,
        ticked: RuleReach?,
        by naming: (RuleReach?, String, [String]) -> RuleRemoval =
            RuleRemoval.naming
    ) -> RuleRemoval {
        guard removal == .everywhere, let editing = reachProfile else {
            return removal
        }
        return naming(ticked, editing, encodedReach?.keyLayers.profiles ?? [])
    }

    /// `named` for a rule's row. "All profiles" ticked on a value the
    /// page's profile still owns in the files is shared on the page
    /// alone, so its trash takes the shared rule too, and spares an
    /// equal own value the tick did not join (#4448).
    func ruleNamed(
        _ removal: RuleRemoval,
        _ row: ReachSubject,
        ticked: RuleReach?
    ) -> RuleRemoval {
        let named = named(
            removal,
            ticked: ticked,
            by: RuleRemoval.namingRule
        )
        let stored = storedRule(of: row) ?? row
        guard named == .everywhere, ticked?.isShared == true,
            let editing = reachProfile,
            layeredReach?.ground(of: stored.family)?
                .follows(stored.key, editing) == false,
            let page = reading(row.family, row.key)
        else { return named }
        return .from(Set(page.profiles).subtracting(page.equalOwn))
    }
}
