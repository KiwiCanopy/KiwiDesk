import Foundation

/// Where a window rule puts a window in Jump to window (#4526).
public enum KiwiHubWindowRule: String, CaseIterable, Sendable,
    APIChoiceType
{
    /// In the list from the start.
    case list
    /// Under More windows, the folded section (#4539); typing finds
    /// it too.
    case more
    /// Nowhere in Jump to window, typing included (#4539).
    case never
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

    /// Where a window is listed: a titled rule decides, then the
    /// app's bare one, then the default. `openExtra` is an extra
    /// window (`isExtraWindow`) that is not minimized, since a
    /// minimized one is in the list (#4525).
    func place(
        app: String?,
        title: String?,
        openExtra: Bool = false
    ) -> KiwiHubWindowRule {
        rule(app: app, title: title) ?? (openExtra ? .more : .list)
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
