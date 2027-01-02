import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Each gap's "Focus border width" box keeps its label on one line in
/// the narrowest Settings window, on the Gaps card and inside a
/// Space's own gaps, in every shipped catalog (#4608).
///
/// Main-actor spend: two hosted views per catalog.
@Suite("Focus border width labels fit (#4608)")
@MainActor
struct GapBorderLabelFitTests {
    @Test("the box's label takes one line in every catalog")
    func labelsFit() {
        defer { LocalizationManager.shared.select("en") }
        // A Space's own gaps sit in a well, the narrower of the two.
        let room =
            PageFit.interior - SettingsMetrics.dependentWellInset * 2
        #expect(PageFit.codes.count >= 11)
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            for group in GapGroup.allCases {
                let width = PageFit.natural(
                    Toggle(group.borderLabel, isOn: .constant(true))
                )
                #expect(width > 100, "\(code) \(group) measured nothing")
                #expect(
                    width <= room,
                    "\(code) \(group): \(width) in \(room)"
                )
            }
        }
    }

    /// The card's help and a changed gap name the choice, and the
    /// slider names the gap, so the two labels say the same words.
    @Test("each label is its gap and the choice's name in every catalog")
    func labelsNameTheChoice() {
        defer { LocalizationManager.shared.select("en") }
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            for group in GapGroup.allCases {
                let words = group.borderLabel
                    .split(whereSeparator: { ":：".contains($0) })
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                #expect(
                    words == [group.label, GapsBordersGateHelp.borderWidth],
                    "\(code): \(group.borderLabel)"
                )
            }
        }
    }
}
