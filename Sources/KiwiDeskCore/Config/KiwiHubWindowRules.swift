import Foundation

/// What a window rule does to a window in Jump to window (#4526).
public enum KiwiHubWindowRule: String, CaseIterable, Sendable,
    APIChoiceType
{
    /// Only typing finds it.
    case search
    /// Listed without a query too.
    case always
}

/// The window rules (`kiwihub.window_rule`, #4526): app-wide, keyed
/// `app` or `app:title` (`AppTitleRule`). Values stay strings, so a
/// file that names a rule of a later release still decodes: an
/// unknown one is skipped and kept. Renaming a rule owes a
/// `ConfigMigration` step.
public struct KiwiHubWindowRules: Equatable, Sendable {
    private(set) var stored: [String: String]

    public init() { stored = [:] }

    /// Keys fold the app's case. Of two spellings of one rule the
    /// last in code-point order wins, so a folded one beats another
    /// at every launch.
    init(stored: [String: String]?) {
        self.stored = (stored ?? [:]).sorted { $0.key < $1.key }
            .reduce(into: [:]) {
                $0[AppTitleRule.normalizedRule($1.key)] = $1.value
            }
    }

    /// The rule for a window of `app`, its `AppRef.listKey`, titled
    /// `title`, or for a hidden app's row, which has no title. A
    /// titled rule beats the app's bare one, the longer text first.
    func rule(app: String?, title: String?) -> KiwiHubWindowRule? {
        guard !stored.isEmpty, let app = app.map(AppTitleRule.appKey)
        else { return nil }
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
        return titled?.rule ?? bare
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
