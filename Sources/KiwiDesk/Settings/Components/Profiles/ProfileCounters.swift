import KiwiDeskCore
import SwiftUI

/// Screen and Space counts leading a saved-profile row and a
/// preset card (#1624). `sentence` is the tooltip; the counters
/// are hidden from VoiceOver, so every surface owes the same
/// `sentence` as its name's `.accessibilityValue`
/// (`ProfileCountersTests`).
struct ProfileCounters: View {
    /// Every screen count the profile knows (#3644).
    let screens: Set<Int>
    let spaces: Int
    var overrides = 0
    /// Every counter pair the list draws: each row is as wide as the
    /// widest, so the names after them share one edge.
    var column: [ProfileCounters] = []

    /// The least a column takes: a span of screens ("1–2") beside
    /// two-digit Spaces at `.subheadline` measures ~83 pt (#3644).
    static let columnWidth: CGFloat = 84

    /// These counters in a list drawing `column`.
    func inColumn(_ column: [ProfileCounters]) -> ProfileCounters {
        var copy = self
        copy.column = column
        return copy
    }

    var sentence: String {
        Self.sentence(screens: screens, spaces: spaces, overrides: overrides)
    }

    var body: some View {
        ZStack(alignment: .leading) {
            ForEach(widths, id: \.self) { digits in
                pair(digits).hidden()
            }
            pair(digits)
        }
        .font(.subheadline)
        .monospacedDigit()
        .foregroundStyle(SettingsTheme.ink2)
        .fixedSize()
        .frame(minWidth: Self.columnWidth, alignment: .leading)
        .contentShape(Rectangle())
        .help(sentence)
        .accessibilityHidden(true)
    }

    private var digits: [String] {
        [screenCountDigits(screens), String(spaces)]
    }

    /// The column's other digit pairs, each once.
    private var widths: [[String]] {
        Set(column.map(\.digits)).subtracting([digits])
            .sorted { $0.lexicographicallyPrecedes($1) }
    }

    private func pair(_ digits: [String]) -> some View {
        HStack(spacing: 10) {
            count(digits[0], symbol: ConceptSymbol.screen)
            count(digits[1], symbol: ConceptSymbol.space)
        }
    }

    private func count(_ value: String, symbol: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).imageScale(.medium)
            Text(verbatim: value)
        }
    }

    /// "1–2 screens · 4 Spaces", with the override count third when
    /// a profile carries any.
    static func sentence(
        screens: Set<Int>,
        spaces: Int,
        overrides: Int = 0
    ) -> String {
        guard overrides > 0 else {
            return L(
                "profiles.summary.pair",
                "%1$@ · %2$@",
                screensRangePhrase(screens),
                spacesPhrase(spaces)
            )
        }
        return L(
            "profiles.summary.triple",
            "%1$@ · %2$@ · %3$@",
            screensRangePhrase(screens),
            spacesPhrase(spaces),
            overridesPhrase(overrides)
        )
    }

    private static func spacesPhrase(_ count: Int) -> String {
        count == 1
            ? L("profiles.spaces.one", "1 Space")
            : L("profiles.spaces.many", "%1$d Spaces", count)
    }

    private static func overridesPhrase(_ count: Int) -> String {
        count == 1
            ? L("profiles.overrides.one", "1 shortcut override")
            : L(
                "profiles.overrides.many",
                "%1$d shortcut overrides",
                count
            )
    }
}
