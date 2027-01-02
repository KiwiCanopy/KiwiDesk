import CoreGraphics
import Foundation

extension GapSetting {
    /// The one word a gap argument takes.
    static let borderWord = "border"

    /// A gap argument as `set_gap_global` / `set_gap_override` take
    /// it: one number (all six gaps), `"border"` (both groups follow
    /// the focus border's width, #4608), or a table with any of
    /// `outer`/`inner` (a number or `"border"`),
    /// `top`/`bottom`/`left`/`right` and
    /// `inner_horizontal`/`inner_vertical` (numbers). A missing edge
    /// takes its group's number, else 10 pt. nil for any other value,
    /// and for an edge beside its group's `"border"`.
    ///
    /// `beneath` gives a following group the numbers it stands on.
    public static func parse(
        from value: JSONValue?,
        beneath: GapSetting
    ) -> GapSetting? {
        if let size = points(value) {
            return .uniform(size)
        }
        if value?.stringValue == borderWord {
            return GapSetting(
                outer: beneath.outer,
                inner: beneath.inner,
                border: Border(outer: true, inner: true)
            )
        }
        guard let table = value?.objectValue, holdsNoStrayWord(table),
            let outer = group(
                "outer",
                edges: ["top", "bottom", "left", "right"],
                in: table
            ),
            let inner = group(
                "inner",
                edges: ["inner_horizontal", "inner_vertical"],
                in: table
            )
        else { return nil }
        var setting = beneath
        setting.border = Border(
            outer: outer == .border,
            inner: inner == .border
        )
        if case .points(let edges) = outer {
            setting.outer = Gaps.Outer(
                top: edges[0],
                bottom: edges[1],
                left: edges[2],
                right: edges[3]
            )
        }
        if case .points(let axes) = inner {
            setting.inner = Gaps.Inner(
                horizontal: axes[0],
                vertical: axes[1]
            )
        }
        return setting
    }

    private enum GroupValue: Equatable {
        case border
        case points([CGFloat])
    }

    /// One group of a gap table, its points in `edges` order; nil
    /// where a value is refused.
    private static func group(
        _ name: String,
        edges: [String],
        in table: [String: JSONValue]
    ) -> GroupValue? {
        let named = edges.compactMap { table[$0] }.filter { $0 != .null }
        var fallback: CGFloat = 10
        if let whole = table[name], whole != .null {
            if whole.stringValue == borderWord {
                return named.isEmpty ? .border : nil
            }
            guard let size = points(whole) else { return nil }
            fallback = size
        }
        return .points(edges.map { points(table[$0]) ?? fallback })
    }

    /// Whether every key but the two groups holds a number, so a word
    /// on an edge or under a misspelt key is refused, never read as
    /// the 10 pt of a missing one.
    private static func holdsNoStrayWord(
        _ table: [String: JSONValue]
    ) -> Bool {
        table.allSatisfy { key, value in
            key == "outer" || key == "inner" || value == .null
                || points(value) != nil
        }
    }

    /// A gap's number. `Double` reads "inf" and "nan", which are
    /// words here, so only a finite one counts.
    private static func points(_ value: JSONValue?) -> CGFloat? {
        guard let size = value?.numberValue, size.isFinite else {
            return nil
        }
        return CGFloat(size)
    }

    /// A look's stored `gap.global` (#1739), read by the config's
    /// own decoder — the wire shape it was extracted in. The gap
    /// commands neither clamp nor refuse a number, so this sets
    /// nothing they could not; nil for any other shape.
    static func stored(_ value: JSONValue) -> GapSetting? {
        guard let data = try? JSONEncoder().encode(value) else {
            return nil
        }
        return try? JSONDecoder().decode(GapSetting.self, from: data)
    }
}
