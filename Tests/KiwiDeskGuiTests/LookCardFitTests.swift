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
    private static let interior = PageFit.interior

    private static func width(_ view: some View) -> CGFloat {
        NSHostingView(rootView: view.fixedSize()).fittingSize.width
    }

    @Test("the My looks buttons fit beside their heading")
    func headerFits() {
        defer { LocalizationManager.shared.select("en") }
        let codes = LocaleCatalog.availableLocales() + ["en"]
        #expect(codes.count >= 11)
        let shelf = LooksShelf(model: makeTestModel())
        for code in codes {
            LocalizationManager.shared.select(code)
            let width = Self.width(shelf.userHeader)
            #expect(width > 150, "\(code) measured nothing")
            #expect(width <= Self.interior, "\(code): \(width)")
        }
    }

    @Test("the Shared look strip fits the card")
    func sharedStripFits() {
        defer { LocalizationManager.shared.select("en") }
        let room = Self.interior
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            let strip = SharedLookRow.strip(selection: .constant(false))
            let width = Self.width(strip)
            #expect(width > 80, "\(code) measured nothing")
            #expect(width <= room, "\(code): \(width) in \(room)")
        }
    }

    @Test("a bundled look's caption is whole on its tile")
    func captionsFit() throws {
        defer { LocalizationManager.shared.select("en") }
        let looks = makeTestModel().core.bundledLooks.map(\.name)
        #expect(looks.count > 4)
        // Beside an always-visible scroll bar.
        let width = LooksShelf.captionWidth(
            interior: PageFit.column - 2 * SettingsMetrics.paneInset
                - 2 * SettingsMetrics.sectionPlateInset
        )
        #expect(width > 100 && width < 140, "\(width)")
        let tour =
            OnboardingLookRow.tileWidth - 2 * PaletteTile<EmptyView>.inset
        let places = [
            (width, LookTile.captionRoom),
            (tour, OnboardingLookRow.captionLines),
        ]
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            for look in looks {
                let caption = try #require(LookDescriptions.caption(for: look))
                for (width, lines) in places {
                    let room = Self.height(
                        Array(repeating: "X", count: lines)
                            .joined(separator: "\n"),
                        width: width
                    )
                    #expect(
                        Self.height(caption, width: width) <= room + 0.5,
                        "\(code) \(look) at \(width): \(caption)"
                    )
                    #expect(
                        PageFit.widestWord(of: caption, .caption2) <= width,
                        "\(code) \(look) breaks a word"
                    )
                }
            }
        }
    }

    private static func height(
        _ text: String,
        width: CGFloat
    ) -> CGFloat {
        NSHostingController(
            rootView: Text(text).font(.caption2).neverHyphenated()
        )
        .sizeThatFits(in: CGSize(width: width, height: 999)).height
    }

    /// What the test above measures is what the tile draws.
    @Test("a tile's caption never hyphenates")
    func captionKeepsItsWords() throws {
        let tile = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Looks/PaletteTile.swift"
            )
        ).filter { !$0.isWhitespace }
        #expect(tile.contains(".font(.caption2).neverHyphenated()"))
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
