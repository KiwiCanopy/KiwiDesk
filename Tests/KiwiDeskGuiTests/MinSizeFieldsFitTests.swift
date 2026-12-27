import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The minimum window size fields keep their letters and their unit
/// (#4152 ▸ lane 7): they never shrink, and the narrowest card holds
/// them beside each layout's whole name in every shipped catalog.
///
/// Main-actor spend: two hosted views per layout and catalog.
@Suite("Minimum size fields fit (#4152)")
@MainActor
struct MinSizeFieldsFitTests {
    private static func fields() -> MinSizeFields {
        MinSizeFields(
            name: { _ in "" },
            width: 1700,
            height: 1700,
            base: { _ in 300 },
            set: { _, _ in }
        )
    }

    private static func natural(_ view: some View) -> CGFloat {
        NSHostingView(rootView: view).fittingSize.width
    }

    @Test("a narrow offer shrinks no letter and no unit")
    func neverShrinks() {
        LocalizationManager.shared.select("en")
        let natural = Self.natural(Self.fields())
        #expect(natural > 200)
        let offered = NSHostingController(rootView: Self.fields())
            .sizeThatFits(in: CGSize(width: 100, height: 60))
        #expect(offered.width >= natural - 0.5)
    }

    @Test("every per-layout row fits its card in every catalog")
    func rowsFit() {
        defer { LocalizationManager.shared.select("en") }
        let codes = LocaleCatalog.availableLocales() + ["en"]
        #expect(codes.count >= 11)
        // The Per layout drawer's, narrower than the master's.
        let interior =
            SettingsShellWidth.narrowestColumn
            - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
            - SettingsMetrics.dependentWellInset * 2
        for code in codes {
            LocalizationManager.shared.select(code)
            let fields = Self.natural(Self.fields())
            for layout in MinSizeText.layouts {
                let label =
                    Self.natural(MinWindowSizeRows.layoutLabel(layout.mode))
                    + MinWindowSizeRows.layoutInset
                #expect(label > 50, "\(code) \(layout) measured nothing")
                #expect(
                    label + fields + 8 <= interior,
                    "\(code) \(layout): \(label) + \(fields) in \(interior)"
                )
            }
        }
    }
}
