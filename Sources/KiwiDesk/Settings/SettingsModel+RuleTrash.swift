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
}
