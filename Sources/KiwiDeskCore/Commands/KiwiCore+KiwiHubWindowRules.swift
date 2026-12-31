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

    /// `kiwihub.set_extra_window_rule(rule)`: every extra window no
    /// rule of its own names.
    func setKiwiHubExtraWindowRule(
        _ args: [JSONValue]
    ) -> CommandResponse {
        guard let raw = args.first?.stringValue,
            let rule = KiwiHubWindowRule(rawValue: raw)
        else { return .expected(KiwiHubWindowRule.self) }
        setAppWide(persisting: false) {
            $0.kiwiHubWindowRules.setExtra(rule)
        }
        return .ok()
    }

    /// `KiwiHubWindowRules.needsQuery` for a window of `app` (#4526);
    /// `title` is nil for a hidden app's row.
    func jumpNeedsQuery(
        _ app: AppRef,
        title: String?,
        openExtra: Bool = false
    ) -> Bool {
        appWide.kiwiHubWindowRules.needsQuery(
            app: app.listKey,
            title: title,
            openExtra: openExtra
        )
    }

    /// Whether only a query lists tracked `window`; nil where it has
    /// no row, a dialog, panel or popup no titled rule names (#4539).
    func jumpNeedsQuery(_ window: ManagedWindow) -> Bool? {
        guard window.needsTitledRule else {
            return jumpNeedsQuery(
                window.appRef,
                title: window.title,
                openExtra: window.isExtraWindow
            )
        }
        return appWide.kiwiHubWindowRules
            .titledRule(app: window.appRef.listKey, title: window.title)
            .map { $0 == .search }
    }
}
