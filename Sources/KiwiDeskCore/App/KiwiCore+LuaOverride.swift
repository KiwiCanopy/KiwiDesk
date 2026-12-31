import Foundation

/// A value `init.lua` set that the stored config replaced in the
/// same load (#3615): one Config Issues row per leaf, read off the
/// keep document, so a new store the document carries reports
/// itself.
extension KiwiCore {
    /// The issues for the leaves `init.lua` changed — `before` the
    /// run against `luaSet` after it — that the load's apply then
    /// changed again, judged against the document now. `reapplied`
    /// is `reapplyActiveProfileState`'s answer. Reads the live
    /// profile's file once, and only where a leaf qualifies.
    func luaOverriddenIssues(
        _ before: JSONValue,
        _ luaSet: JSONValue,
        reapplied: Bool
    ) -> [ConfigIssue] {
        let final = keepDocument
        let base = TilingSettings().keepJSON ?? .null
        // The run's float guess is its base, which starts from the
        // default (`luaRunDocument`).
        let before = KeepPointer.setting(
            .bool(FloatGuess.enabledByDefault),
            at: [KeepRoot.floatAutomatically],
            in: before
        )
        let overridden = KeepFamily.inEffect(
            KeepFamily.diff(before, luaSet).filter {
                Self.isOverride(
                    $0,
                    docs: (before, luaSet, final),
                    base: base
                )
            },
            in: [before, luaSet, final]
        )
        guard !overridden.isEmpty else { return [] }
        let winner = loadWinner(reapplied: reapplied)
        var judge = keepJudge(
            live: final,
            judging: overridden
        )
        judge.pathsAreReported = true
        return overridden.compactMap { path in
            overrideSource(of: path, winner: winner, judge: judge).map {
                ConfigIssue(
                    source: $0,
                    kind: .luaOverridden(setting: Self.settingName(path))
                )
            }
        }
    }

    /// The keep document as the `init.lua` run left it: the float
    /// guess is the base the run declared, which a load's verbs
    /// write in place of the live guess the reset keeps.
    var luaRunDocument: JSONValue {
        KeepPointer.setting(
            .bool(globalRuleBase.floatAutomatically),
            at: [KeepRoot.floatAutomatically],
            in: keepDocument
        )
    }

    /// Whether the apply moved a leaf Lua set. A layout leaf counts
    /// only for a Space alive throughout, as a change report's does.
    /// A setting Lua put at its default is left out, since the run's
    /// starting value differs between a launch and a reload.
    private static func isOverride(
        _ path: [String],
        docs: (before: JSONValue, set: JSONValue, final: JSONValue),
        base: JSONValue
    ) -> Bool {
        let set = KeepPointer.value(at: path, in: docs.set)
        let now = KeepPointer.value(at: path, in: docs.final)
        guard set != now else { return false }
        switch path.first {
        case KeepRoot.spaceModes?:
            return set != nil && now != nil
                && KeepPointer.value(at: path, in: docs.before) != nil
        case KeepRoot.arrangement?:
            // A pin's slot is read in the order live then, which the
            // apply may change under a pin nobody moved.
            return !KeepArrangement.needsSave(path)
        case KeepRoot.settings?:
            return set
                != KeepPointer.value(at: Array(path.dropFirst()), in: base)
        default:
            return true
        }
    }

    /// The leaf as its JSON key: a setting by its path under
    /// `settings` (`kiwishelf.dim_factor`), an app-wide value by its
    /// `gui.json` group, a rule or layout as `root[key]`.
    static func settingName(_ path: [String]) -> String {
        guard let root = path.first else { return "" }
        let rest = Array(path.dropFirst())
        switch root {
        case KeepRoot.shared:
            return settingName(rest)
        case KeepRoot.settings, KeepRoot.appWide:
            return rest.joined(separator: ".")
        case KeepRoot.arrangement:
            return settingName(rest)
        default:
            return rest.isEmpty
                ? root : "\(root)[\(rest.joined(separator: "."))]"
        }
    }
}

/// What the load's own apply installed over `init.lua`'s values.
private enum LoadWinner {
    case profile(String)
    /// A composed Standard: built in, so only the shared look a
    /// GUI-managed one wears is stored config.
    case standard
    /// No re-apply: `gui.json`'s structured apply alone.
    case sidecar
    /// A Lua-owned load nothing re-applied over.
    case none
}

extension KiwiCore {
    fileprivate func loadWinner(reapplied: Bool) -> LoadWinner {
        guard reapplied else { return isGuiManaged ? .sidecar : .none }
        if let name = profiles.currentName { return .profile(name) }
        return .standard
    }

    /// The file whose value won, or nil where no stored config did:
    /// a built-in Standard's own leaf, a Lua-owned load's app-wide
    /// value.
    fileprivate func overrideSource(
        of path: [String],
        winner: LoadWinner,
        judge: KeepJudge
    ) -> String? {
        switch judge.verdict(of: path)?.owner {
        case .sharedLook?, .sharedRules?: return "gui.json"
        default: break
        }
        if path.first == KeepRoot.appWide {
            return isGuiManaged ? "gui.json" : nil
        }
        switch winner {
        case .profile(let name): return "\(name).json"
        case .standard:
            // Its rules are `gui.json`'s; its layouts, arrangement and
            // settings are built in, save the look it wears.
            guard isGuiManaged, path.first != KeepRoot.spaceModes,
                path.first != KeepRoot.arrangement
            else { return nil }
            guard path.first == KeepRoot.settings else { return "gui.json" }
            let look = KeepJudge.isLookLeaf(Array(path.dropFirst()))
            return look ? "gui.json" : nil
        case .sidecar: return "gui.json"
        case .none: return nil
        }
    }
}
