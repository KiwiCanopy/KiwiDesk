import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A row's label takes a second line at the narrowest column rather
/// than cut it (#4152 ▸ 2b, ui-designer): the Space switches card's
/// longest label beside its pop-up, and KiwiVision's Maximize label
/// in its label column beside its strip, fit the card in at most two
/// lines in every catalog.
///
/// Main-actor spend: two hosted rows per catalog.
@Suite("A trailing control's label wraps (#4152)")
@MainActor
struct DropdownRowLabelWrapTests {
    private static var interior: CGFloat {
        SettingsShellWidth.goalColumn
            - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
    }

    @Test("the longest label wraps to two lines at most")
    func labelWraps() {
        defer { LocalizationManager.shared.select("en") }
        let codes = LocaleCatalog.availableLocales() + ["en"]
        #expect(codes.count >= 11)
        let label = { SpaceSwitchCard.spaceScrollTransitionLabel }
        var wrapped = false
        for code in codes {
            LocalizationManager.shared.select(code)
            let one = Self.size(of: "Ag").height
            let row = Self.size(of: label())
            #expect(one > 10, "\(code) measured nothing")
            #expect(
                row.width <= Self.interior,
                "\(code): \(row.width) in \(Self.interior)"
            )
            #expect(
                row.height < one * 2.6,
                "\(code): \(row.height) tall, one line \(one)"
            )
            wrapped = wrapped || row.height > one * 1.5
        }
        // A cut one-line label passes both bounds; a wrap shows.
        #expect(wrapped, "no catalog's label took a second line")
    }

    @Test("a label-column row wraps rather than cuts")
    func columnLabelWraps() {
        defer { LocalizationManager.shared.select("en") }
        var wrapped = false
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            let label = SettingsCatalog.kiwiVision.focusedFill.text
            let one = Self.maximize("Ag").height
            let row = Self.maximize(label)
            #expect(
                row.width <= Self.interior,
                "\(code): \(row.width) in \(Self.interior)"
            )
            #expect(
                row.height < one * 2.6,
                "\(code): \(row.height) tall, one line \(one)"
            )
            wrapped = wrapped || row.height > one * 1.5
        }
        #expect(wrapped, "no catalog's label took a second line")
    }

    /// KiwiVision's Maximize strip under `label`, at the interior.
    private static func maximize(_ label: String) -> CGSize {
        var pick = VisionMaximize.off
        let row = SegmentedPicker(
            label,
            selection: Binding(get: { pick }, set: { pick = $0 }),
            options: KiwiVisionMaximizeRow.options
        )
        return NSHostingController(rootView: row)
            .sizeThatFits(in: CGSize(width: interior, height: 1000))
    }

    /// A Space switches row with `label`, at the card's interior.
    private static func size(of label: String) -> CGSize {
        var pick = SpaceTransition.slide
        let row = DropdownRow(
            label: label,
            spokenValue: SpaceSwitchCard.spaceTransitionTitle(pick)
        ) {
            Picker(
                label,
                selection: Binding(get: { pick }, set: { pick = $0 })
            ) {
                ForEach(SpaceTransition.allCases, id: \.self) {
                    Text(SpaceSwitchCard.spaceTransitionTitle($0)).tag($0)
                }
            }
        }
        return NSHostingController(rootView: row)
            .sizeThatFits(in: CGSize(width: interior, height: 1000))
    }
}
