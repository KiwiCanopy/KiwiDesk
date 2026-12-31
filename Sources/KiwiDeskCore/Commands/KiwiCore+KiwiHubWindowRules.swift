import Foundation

extension KiwiCore {
    /// `kiwihub.set_window_rule(app, rule, title?)` (#4526).
    func setKiwiHubWindowRule(_ args: [JSONValue]) -> CommandResponse {
        guard let app = ruleApp(args) else { return noApp }
        guard let raw = args.dropFirst().first?.stringValue,
            let rule = KiwiHubWindowRule(rawValue: raw)
        else { return .expected(KiwiHubWindowRule.self) }
        let key = AppTitleRule.rule(app: app, title: ruleTitle(args, at: 2))
        setAppWide(persisting: false) {
            $0.kiwiHubWindowRules.set(rule, at: key)
        }
        return .ok()
    }

    /// `kiwihub.remove_window_rule(app, title?)`: that one rule; the
    /// app's others stay.
    func removeKiwiHubWindowRule(_ args: [JSONValue]) -> CommandResponse {
        guard let app = ruleApp(args) else { return noApp }
        let key = AppTitleRule.rule(app: app, title: ruleTitle(args, at: 1))
        var rules = appWide.kiwiHubWindowRules
        guard rules.set(nil, at: key) else {
            return .fail("no KiwiHub window rule for \(key)")
        }
        setAppWide(persisting: false) { $0.kiwiHubWindowRules = rules }
        return .ok()
    }

    /// Whether only a query lists a window of `app` (#4526): its
    /// rule, else `byDefault`. `title` is nil for a hidden app's row.
    func jumpNeedsQuery(
        _ app: AppRef,
        title: String?,
        byDefault: Bool = false
    ) -> Bool {
        switch appWide.kiwiHubWindowRules.rule(
            app: app.listKey,
            title: title
        ) {
        case .search?: true
        case .always?: false
        case nil: byDefault
        }
    }
}
