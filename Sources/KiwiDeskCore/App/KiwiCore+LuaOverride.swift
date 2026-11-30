import Foundation

/// A value `init.lua` set that the stored config replaced in the
/// same load (#3615): one Config Issues row per leaf, read off the
/// keep document, so a new store the document carries reports
/// itself.
extension KiwiCore {
    /// The issues for the leaves `init.lua` changed — `before` the
    /// run against `luaSet` after it — that the load's apply then
    /// changed again, judged against the document now. Reads the
    /// live profile's file once, and only where a leaf qualifies.
    func luaOverriddenIssues(
        before: JSONValue,
        luaSet: JSONValue
    ) -> [ConfigIssue] {
        let final = keepDocument
        let overridden = KeepPointer.diff(before, luaSet).filter {
            Self.isOverride($0, luaSet: luaSet, final: final)
        }
        guard !overridden.isEmpty else { return [] }
        let judge = keepJudge(
            live: final,
            judgingRules: overridden.contains(where: Self.isRulePath)
        )
        return overridden.map { path in
            ConfigIssue(
                source: overrideSource(of: path, judge: judge),
                kind: .luaOverridden(setting: Self.settingName(path))
            )
        }
    }

    /// Whether the apply moved a leaf Lua set. A layout leaf counts
    /// only for a Space alive on both sides, as a change report's
    /// does.
    private static func isOverride(
        _ path: [String],
        luaSet: JSONValue,
        final: JSONValue
    ) -> Bool {
        let set = KeepPointer.value(at: path, in: luaSet)
        let now = KeepPointer.value(at: path, in: final)
        guard set != now else { return false }
        guard path.first == KeepRoot.spaceModes else { return true }
        return set != nil && now != nil
    }

    /// The leaf as its JSON key: a stored setting by its path under
    /// `settings` (`kiwishelf.dim_factor`), any other by its root.
    static func settingName(_ path: [String]) -> String {
        let rest =
            path.first == KeepRoot.settings
            ? Array(path.dropFirst()) : path
        return rest.joined(separator: ".")
    }

    /// The file whose value won: the owner `KeepJudge` names, else
    /// the live profile's file, which a Lua-owned load re-applies.
    private func overrideSource(
        of path: [String],
        judge: KeepJudge
    ) -> String {
        switch judge.verdict(of: path)?.owner {
        case .profile?:
            if let page = judge.page { return "\(page).json" }
        case .sharedLook?, .sharedRules?:
            return "gui.json"
        default: break
        }
        if path.first == KeepRoot.appWide { return "gui.json" }
        if let name = profiles.currentName { return "\(name).json" }
        return isGuiManaged ? "gui.json" : "init.lua"
    }
}
