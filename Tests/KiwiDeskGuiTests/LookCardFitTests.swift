import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Look card at the narrowest column (#4152 ▸ Ruling 13): the My
/// looks buttons beside their heading and the Shared look strip fit
/// in every catalog, and the shelf's tile is a desktop's shape.
/// Main-actor spend: one hosted row per catalog.
@Suite("Look card fits the narrowest column (#4152)")
@MainActor
struct LookCardFitTests {
    private static let interior =
        SettingsShellWidth.goalColumn
        - (SettingsMetrics.paneInset + SettingsMetrics.sectionPlateInset) * 2

    private static func width(_ view: some View) -> CGFloat {
        NSHostingView(rootView: view.fixedSize()).fittingSize.width
    }

    @Test("the My looks buttons fit beside their heading")
    func headerFits() {
        defer { LocalizationManager.shared.select("en") }
        let codes = LocaleCatalog.availableLocales() + ["en"]
        #expect(codes.count >= 11)
        for code in codes {
            LocalizationManager.shared.select(code)
            let row = HStack(spacing: 8) {
                Text(L("looks.mine", "My looks")).font(.headline)
                ForEach(
                    [
                        LooksShelf.browseShort, LooksShelf.importShort,
                        LooksShelf.shareShort,
                    ],
                    id: \.self
                ) { title in
                    Button {
                    } label: {
                        Label(title, systemImage: "square.and.arrow.down")
                    }
                    .settingsActionButton()
                    .controlSize(.small)
                }
            }
            let width = Self.width(row)
            #expect(width > 150, "\(code) measured nothing")
            #expect(width <= Self.interior, "\(code): \(width)")
        }
    }

    @Test("the Shared look strip fits beside its label")
    func sharedStripFits() {
        defer { LocalizationManager.shared.select("en") }
        let room = Self.interior - SettingsMetrics.labelColumn - 8
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            let strip = SharedLookRow.strip(selection: .constant(false))
            let width = Self.width(strip)
            #expect(width > 80, "\(code) measured nothing")
            #expect(width <= room, "\(code): \(width) in \(room)")
        }
    }

    /// A desktop's 16:10 at whatever width the grid gives, and the
    /// palettes' plate its own height.
    @Test("a look's plate keeps a desktop's shape")
    func plateShape() {
        for width in [142.7, 160, 211] as [CGFloat] {
            let heights = [true, false].map { desktop in
                NSHostingView(
                    rootView: PaletteTile(
                        name: "Kiwi",
                        isApplied: false,
                        desktopPlate: desktop
                    ) {
                        Color.red
                    }
                    .frame(width: width)
                ).fittingSize.height
            }
            let plate = width - PaletteTile<EmptyView>.inset * 2
            let taller =
                plate / HomeCardBarsTile.screenAspect
                - PaletteTile<EmptyView>.plateHeight
            #expect(abs(heights[0] - heights[1] - taller) <= 1, "\(width)")
        }
    }
}
