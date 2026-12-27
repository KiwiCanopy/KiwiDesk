import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Built-in's chips stand on two lines at the narrowest page in
/// every catalog (#4152 ▸ lane 5b): a third line eats the pinned
/// height of a 480 pt window.
///
/// Main-actor spend: one row laid out per catalog, with no wait.
@Suite("Shortcuts chips fit two lines (#4152)", .serialized)
@MainActor
struct ShortcutsJumpFitTests {
    @Test("at most two lines at the narrowest column, in every catalog")
    func twoLines() {
        defer { LocalizationManager.shared.select("en") }
        let column = SettingsShellWidth.narrowestColumn
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            let one = height([.focus], width: column)
            let all = height(ShortcutsJumpGroup.allCases, width: column)
            // One line more is a chip and a gap.
            let line = height([.focus, .focus], width: 1) - one
            #expect(line > 20, "\(code): the row never wrapped")
            #expect(all <= one + line + 1, "\(code): \(all)")
        }
    }

    private func height(
        _ groups: [ShortcutsJumpGroup],
        width: CGFloat
    ) -> CGFloat {
        NSHostingController(
            rootView: ShortcutsJumpBar(
                tracker: ShortcutsJumpTracker(),
                groups: groups
            ) { _ in }
            .frame(width: max(width, 1))
        )
        .sizeThatFits(in: CGSize(width: width, height: 2000)).height
    }
}
