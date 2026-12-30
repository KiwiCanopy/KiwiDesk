import Foundation

/// Classifies `init.lua` by whether it touches GUI-managed vocabulary
/// (#55, #116).
public enum ManagedConfig {
    /// Tokens matched against non-comment lines that force the raw
    /// Lua editor. Known limitation: receiver aliasing
    /// (`local K = KiwiDesk; K.bind(…)`) escapes this token scan —
    /// a deliberate tradeoff, and the stakes are why bindings stay
    /// in ONE home (O7): an evading bind is registered by
    /// init.lua, then silently unregistered when the structured
    /// loader resets.
    public static let managedTokens: [String] = [
        "app_rules",
        "titled_app_rules",
        "float_rules",
        "tile_rules",
        "ignore_rules",
        "KiwiDesk.bind(",
        "KiwiDesk.define_layer(",
        "KiwiDesk.define_sequence(",
        "KiwiDesk.bind_profile_to_desktop(",
        // A gesture binding is a binding (#3297): one home, as
        // `KiwiDesk.bind` (`local g = gesture` escapes too).
        "gesture.bind(",
        "gesture.unbind(",
        "gesture.restore_defaults(",
    ]

    /// True if code touches GUI-managed vocabulary (`gui.json` ownership).
    public static func hasForeignCode(_ source: String) -> Bool {
        classify(source).foreign
    }

    /// True if non-blank, non-comment Lua code exists in source.
    public static func hasCustomCode(_ source: String) -> Bool {
        classify(source).custom
    }

    /// Whether the config declares any managed SETTING — the
    /// first-launch seed gate (#354): a hand-written config using
    /// `set_*` verbs is Lua-owned and must never be seeded over,
    /// while a hooks-only file still earns the GUI defaults.
    public static func declaresManagedSettings(
        _ source: String
    ) -> Bool {
        classify(source).foreign || hasLiveSettingVerb(source)
    }

    /// Live call to any `set_*` settings verb on KiwiDesk or layout
    /// namespaces.
    private static func hasLiveSettingVerb(
        _ source: String
    ) -> Bool {
        for raw in source.components(separatedBy: "\n") {
            let line = raw.trimmed
            guard !line.isEmpty, !line.hasPrefix("--") else {
                continue
            }
            if lineHasSettingVerb(line) { return true }
        }
        return false
    }

    /// The lens verbs, which write the live `kiwivision.lenses`
    /// group as a `set_*` verb does (#3317). Matched by name, so
    /// the no-parenthesis call forms (`define_lens{…}`) count; no
    /// receiver may run into the name, and an alias
    /// (`local kv = kiwivision`) escapes, as `KiwiDesk.bind`'s does.
    static let lensVerbs = [
        "kiwivision.define_lens",
        "kiwivision.delete_lens",
        "kiwivision.rename_lens",
    ]

    /// The lineup verbs, which write the live lineups as the lens
    /// verbs write the lenses (#3821 ruling 15), matched the same way.
    static let lineupVerbs = [
        "KiwiDesk.define_lineup",
        "KiwiDesk.delete_lineup",
    ]

    /// Single definition of setting-verb vocabulary across namespaces.
    static func lineHasSettingVerb(_ line: String) -> Bool {
        if line.contains("KiwiDesk.set_") { return true }
        // `border.fit_gaps` rewrites global gap from border width.
        if line.contains("border.fit_gaps") { return true }
        // A lens is a setting, never a binding (#3317 ruling), and
        // so is a lineup.
        for verb in lensVerbs + lineupVerbs {
            let name =
                #"(?<![\w.])"#
                + NSRegularExpression.escapedPattern(for: verb)
                + #"(?!\w)"#
            if line.range(of: name, options: .regularExpression)
                != nil
            {
                return true
            }
        }
        // The clipboard's settings are this Mac's own file's, never
        // `gui.json`'s, so setting one owns no config (#4167).
        for ns in APIReference.namespaces.keys
        where ns != "clipboard" && !settersAreCLIOnly(ns)
            && line.contains("\(ns).set_")
        {
            return true
        }
        return false
    }

    /// Whether Lua has none of the table's `set_*` verbs (#4368).
    private static func settersAreCLIOnly(_ namespace: String) -> Bool {
        let setters = (APIReference.namespaces[namespace] ?? [])
            .filter { $0.hasPrefix("set_") }
        return !setters.isEmpty
            && setters.allSatisfy {
                APIReference.cliOnly.contains("\(namespace).\($0)")
            }
    }

    /// Whether line opens a foreign construct matching `managedTokens`.
    static func lineMatchesForeignToken(_ line: String) -> Bool {
        for token in managedTokens
        where lineMatchesToken(line, token: token) {
            return true
        }
        return false
    }

    /// Whether line opens a managed construct commented out on adopt (#355).
    static func lineDeclaresManaged(_ line: String) -> Bool {
        lineMatchesForeignToken(line) || lineHasSettingVerb(line)
    }

    /// Single-pass classifier returning (foreign, custom) flags.
    public static func classify(
        _ source: String
    ) -> (foreign: Bool, custom: Bool) {
        let foreign = touchesManagedVocabulary(source)
        let custom = foreign || isCode(source)
        return (foreign: foreign, custom: custom)
    }

    /// True if text contains non-comment code lines
    /// (`ManagedConfigTests.blockCommentInteriorIsTreatedAsCode`).
    private static func isCode(_ text: String) -> Bool {
        for line in text.components(separatedBy: "\n") {
            let t = line.trimmed
            guard !t.isEmpty else { continue }
            if !t.hasPrefix("--") { return true }
        }
        return false
    }

    /// True if any active line matches managed vocabulary tokens.
    private static func touchesManagedVocabulary(
        _ text: String
    ) -> Bool {
        for line in text.components(separatedBy: "\n") {
            let t = line.trimmed
            guard !t.isEmpty else { continue }
            if t.hasPrefix("--") { continue }
            if lineMatchesForeignToken(t) { return true }
        }
        return false
    }

    /// Matches line against token taking method parentheses and word
    /// boundaries.
    private static func lineMatchesToken(
        _ line: String,
        token: String
    ) -> Bool {
        if token.hasSuffix("(") {
            let norm = line.replacingOccurrences(
                of: #"\s+\("#,
                with: "(",
                options: .regularExpression
            )
            // No receiver may run into the token: `scroll_gesture`
            // and the retired `trackpad_gesture` end in it (#3297).
            // Trade: a token reached through a table
            // (`_G.gesture.bind(`) escapes, as an alias does.
            let anchored =
                #"(?<![\w.])"#
                + NSRegularExpression.escapedPattern(for: token)
            return norm.range(
                of: anchored,
                options: .regularExpression
            ) != nil
        }
        let pat =
            #"\b"#
            + NSRegularExpression.escapedPattern(for: token)
            + #"\s*="#
        return line.range(
            of: pat,
            options: .regularExpression
        ) != nil
    }
}

extension StringProtocol {
    /// Trims whitespaces and newlines across CRLF line endings.
    fileprivate var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
