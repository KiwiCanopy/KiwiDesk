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

    /// `KiwiHubWindowRules.place` for a window of `app` (#4526);
    /// `title` is nil for a hidden app's row.
    func jumpPlace(
        _ app: AppRef,
        title: String?,
        openExtra: Bool = false
    ) -> KiwiHubWindowRule {
        appWide.kiwiHubWindowRules.place(
            app: app.listKey,
            title: title,
            openExtra: openExtra
        )
    }

    /// Where tracked `window` is listed; nil where it has no row, a
    /// dialog, panel or popup no titled rule lists (#4539).
    func jumpPlace(_ window: ManagedWindow) -> KiwiHubWindowRule? {
        guard window.needsTitledRule else {
            return jumpPlace(
                window.appRef,
                title: window.title,
                openExtra: window.isExtraWindow
            )
        }
        let rule = appWide.kiwiHubWindowRules
            .titledRule(app: window.appRef.listKey, title: window.title)
        // On `never` it is as without a rule.
        return rule == .never ? nil : rule
    }
}
