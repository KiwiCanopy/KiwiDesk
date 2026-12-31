import Foundation

/// What a window rule does to a window in Jump to window (#4526).
public enum KiwiHubWindowRule: String, CaseIterable, Sendable,
    APIChoiceType
{
    /// Only typing finds it.
    case search
    /// Listed without a query too.
    case list
}

/// The window rules (`kiwihub.window_rule`, #4526): app-wide, keyed
/// `app` or `app:title` (`AppTitleRule`), beside one for every extra
/// window (`kiwihub.extra_window_rule`). Values stay strings, so a
/// file that names a rule of a later release still decodes: an
/// unknown one is skipped and kept. Renaming a rule owes a
/// `ConfigMigration` step reaching both keys.
public struct KiwiHubWindowRules: Equatable, Sendable {
    private(set) var stored: [String: String]
    /// The rule for every extra window; nil is `search`, the default.
    private(set) var storedExtra: String?

    public init() { stored = [:] }

    /// Keys fold the app's case. Of two spellings of one rule the
    /// last in code-point order wins, so a folded one beats another
    /// at every launch.
    init(stored: [String: String]?, extra: String? = nil) {
        storedExtra = Self.stored(extra: extra)
        self.stored = (stored ?? [:]).sorted { $0.key < $1.key }
            .reduce(into: [:]) {
                $0[AppTitleRule.normalizedRule($1.key)] = $1.value
            }
    }

    /// The rule for a window of `app`, its `AppRef.listKey`, titled
    /// `title`, or for a hidden app's row, which has no title. A
    /// titled rule beats the app's bare one, the longer text first.
    func rule(app: String?, title: String?) -> KiwiHubWindowRule? {
        let match = match(app: app, title: title)
        return match.titled ?? match.bare
    }

    /// The titled rule alone, which reaches a dialog, panel or popup
    /// too (#4539); the app's bare one never does.
    func titledRule(app: String?, title: String) -> KiwiHubWindowRule? {
        match(app: app, title: title).titled
    }

    private func match(
        app: String?,
        title: String?
    ) -> (titled: KiwiHubWindowRule?, bare: KiwiHubWindowRule?) {
        guard !stored.isEmpty, let app = app.map(AppTitleRule.appKey)
        else { return (nil, nil) }
        var bare: KiwiHubWindowRule?
        var titled: (text: String, rule: KiwiHubWindowRule)?
        for (key, value) in stored {
            let parsed = AppTitleRule.parse(key)
            guard parsed.app == app,
                let rule = KiwiHubWindowRule(rawValue: value)
            else { continue }
            guard let text = parsed.title else {
                bare = rule
                continue
            }
            guard let title, WindowTitleMatch.matches(title, text),
                titled.map({ TitledSpaceRules.precedes(text, $0.text) })
                    ?? true
            else { continue }
            titled = (text, rule)
        }
        return (titled?.rule, bare)
    }

    /// Whether only a query lists a window: a titled rule decides,
    /// then the app's bare one, then the extra windows' own.
    /// `openExtra` is an extra window (`isExtraWindow`) that is not
    /// minimized, since a minimized one is listed at rest (#4525).
    func needsQuery(
        app: String?,
        title: String?,
        openExtra: Bool = false
    ) -> Bool {
        switch rule(app: app, title: title) {
        case .search?: true
        case .list?: false
        case nil:
            openExtra && storedExtra != KiwiHubWindowRule.list.rawValue
        }
    }

    /// Sets the rule for every extra window.
    mutating func setExtra(_ rule: KiwiHubWindowRule) {
        storedExtra = Self.stored(extra: rule.rawValue)
    }

    private static func stored(extra: String?) -> String? {
        extra == KiwiHubWindowRule.search.rawValue ? nil : extra
    }

    /// Sets the rule at `key`, or removes it for nil; false where nil
    /// found none.
    @discardableResult
    mutating func set(_ rule: KiwiHubWindowRule?, at key: String) -> Bool {
        let key = AppTitleRule.normalizedRule(key)
        let held = stored[key] != nil
        stored[key] = rule?.rawValue
        return rule != nil || held
    }
}
