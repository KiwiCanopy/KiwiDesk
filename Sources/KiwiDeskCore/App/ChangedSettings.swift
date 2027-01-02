import Foundation

/// The leaves where a live keep-document root differs from its
/// built-in default, as `pointer = JSON` lines (#3214).
///
/// A value prints in full only where the schema, a filled sample of
/// the root, declares every key on its path and the value is a
/// number, a length, a switch, a colour, a chord or one of
/// KiwiDesk's own words. Anything else is counted or reads `not
/// shown`, so a setting added later shows no user text until its
/// sample says what it holds. Which strings are the user's own is
/// asked of the position, never of the word: an app may be named
/// `stack`.
struct ChangedSettings {
    /// In a schema: a string the user may have written.
    static let userText = "\u{0}"
    /// In a schema, the one key of a map keyed by Space, and of one
    /// keyed by screen. Apart, since a Space may be named `24/7`.
    static let anySpace = "1"
    static let anyScreen = "1/1"

    let spaces: SpaceLabels

    func lines(
        root: String,
        base: JSONValue?,
        live: JSONValue?,
        schema: JSONValue?
    ) -> [String] {
        lines([root], base, live, schema ?? .object([:]))
    }

    private func lines(
        _ path: [String],
        _ base: JSONValue?,
        _ live: JSONValue?,
        _ schema: JSONValue
    ) -> [String] {
        if base == live { return [] }
        let name = KeepPointer.string(path)
        guard case .object(let known) = schema, !known.isEmpty,
            let before = Self.members(base), let after = Self.members(live)
        else { return ["\(name) = \(Self.text(live, schema))"] }
        var hidden = 0
        var out: [String] = []
        for key in Set(before.keys).union(after.keys).sorted()
        where before[key] != after[key] {
            guard let (label, inner) = member(key, of: known) else {
                hidden += 1
                continue
            }
            out += lines(path + [label], before[key], after[key], inner)
        }
        if hidden > 0 {
            out.append("\(name) = \(Self.entries(hidden)) not shown")
        }
        return out
    }

    /// How `key` prints and what it holds, nil where the schema does
    /// not declare it.
    private func member(
        _ key: String,
        of known: [String: JSONValue]
    ) -> (String, JSONValue)? {
        if known.count == 1, let inner = known[Self.anySpace] {
            return spaces[key].map { ($0, inner) }
        }
        if known.count == 1, let inner = known[Self.anyScreen] {
            return ScreenSlotKey(parsing: key).map { _ in (key, inner) }
        }
        return known[key].map { (key, $0) }
    }

    /// An absent group has no members; a value that is none is nil.
    private static func members(_ value: JSONValue?) -> [String: JSONValue]? {
        switch value {
        case nil, .null?: [:]
        case .object(let map)?: map
        default: nil
        }
    }

    // MARK: Values

    /// `n entries`, as a count line and a list's own reads.
    static func entries(_ count: Int) -> String {
        count == 1 ? "1 entry" : "\(count) entries"
    }

    private static func text(
        _ live: JSONValue?,
        _ schema: JSONValue
    ) -> String {
        guard let live else { return "unset" }
        if admits(live, schema) { return compact(live) }
        switch (live, schema) {
        case (.array(let list), _): return entries(list.count)
        case (.object(let map), .object): return entries(map.count)
        case (.string, _): return "text, not shown"
        default: return "not shown"
        }
    }

    /// Whether `value` can hold nothing of the user's own where the
    /// schema holds `sample`.
    private static func admits(
        _ value: JSONValue,
        _ sample: JSONValue
    ) -> Bool {
        if isLength(value), isLength(sample) { return true }
        switch (value, sample) {
        case (_, .string(userText)):
            return false
        case (.array(let list), .array(let samples)):
            guard let sample = samples.first else { return list.isEmpty }
            return list.allSatisfy { admits($0, sample) }
        case (.object(let map), .object(let known)):
            return map.allSatisfy { key, value in
                known[key].map { admits(value, $0) } ?? false
            }
        case (.array, _), (.object, _), (_, .array), (_, .object):
            return false
        case (.string(let text), .string("")):
            return text.isEmpty || HexColor.parse(text) != nil
        case (.string(let text), .string(let sample)):
            return isClosed(text) && isClosed(sample)
        case (.string(let text), _):
            return isWord(text)
        default:
            return true
        }
    }

    /// A number, or a `MaximizeLength` in points: the two spell one
    /// setting.
    private static func isLength(_ value: JSONValue) -> Bool {
        if case .number = value { return true }
        guard let map = value.objectValue, map.count == 1,
            case .number? = map["points"]
        else { return false }
        return true
    }

    /// Whether a string is no text of the user's own, where the
    /// schema's is none either.
    private static func isClosed(_ text: String) -> Bool {
        isWord(text) || HexColor.parse(text) != nil
            || KeyCombo.parse(text) != nil
    }

    private static func isWord(_ text: String) -> Bool {
        words.contains(text)
            || text.hasSuffix("%") && Double(text.dropLast()) != nil
    }

    /// Every word a command takes as a choice, and those only a
    /// stored value spells.
    private static let words: Set<String> = {
        var words: Set<String> = [
            "auto", "off", NaturalScrolling.systemSpelling,
        ]
        words.formUnion(GapSetting.Group.allCases.map(\.rawValue))
        for argument in APIReference.entries.flatMap(\.record.arguments) {
            if case .choice(let choice) = argument.kind {
                words.formUnion(choice.values)
            }
        }
        return words
    }()

    /// `value` as one line of key-sorted JSON.
    private static func compact(_ value: JSONValue) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(value) else { return "?" }
        return String(decoding: data, as: UTF8.self)
    }
}

/// How the exported log's header names a Space: a number or a `T3` as it
/// is, any other name as `named Space 1`, since the user chose it.
/// One reading of the Spaces' order serves the layout lines and the
/// settings, so a label means one Space in both.
struct SpaceLabels {
    private var named: [String: String] = [:]

    init(_ spaces: [SpaceID]) {
        for space in spaces where !space.hasStandardName {
            named[space.raw] = "named Space \(named.count + 1)"
        }
    }

    /// Nil for a name no live Space has.
    subscript(_ raw: String) -> String? {
        SpaceID(raw).hasStandardName ? raw : named[raw]
    }
}
