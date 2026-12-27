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

    /// A span of screens ("1–2") beside two-digit Spaces at
    /// `.subheadline` measures ~83 pt (#3644); a gap ("1 or 3")
    /// grows its own row.
    static let columnWidth: CGFloat = 84

    var sentence: String {
        Self.sentence(screens: screens, spaces: spaces, overrides: overrides)
    }

    var body: some View {
        HStack(spacing: 10) {
            count(screenCountDigits(screens), symbol: ConceptSymbol.screen)
            count(String(spaces), symbol: ConceptSymbol.space)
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
