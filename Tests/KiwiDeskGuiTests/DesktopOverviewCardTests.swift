import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The KiwiHub page's Spaces side card and the row it switches
/// (#4460). The value and the verb are `KiwiHubSpacePartsTests`'.
@Suite("Spaces side card (#4460)")
@MainActor
struct DesktopOverviewCardTests {
    private func makeModel() -> SettingsModel {
        LocalizationManager.shared.select("en")
        let model = makeTestModel(core: makeTestCore())
        model.guiManaged = true
        return model
    }

    @Test("a switch turns its own part on and off")
    func switches() {
        let model = makeModel()
        #expect(model.isSpacePartOn(.icon) && !model.isSpacePartOn(.layout))
        model.setSpacePart(.layout, on: true)
        #expect(model.appWide.kiwiHubSpaceParts.shown == [.icon, .layout])
        model.setSpacePart(.icon, on: false)
        #expect(model.appWide.kiwiHubSpaceParts.shown == [.layout])
        model.setSpacePart(.layout, on: false)
        model.setSpacePart(.icon, on: true)
        #expect(model.appWide.kiwiHubSpaceParts == KiwiHubSpaceParts())
    }

    @Test("under init.lua the card writes nothing")
    func luaOwned() {
        let model = makeModel()
        model.guiManaged = false
        model.setSpacePart(.icon, on: false)
        #expect(model.isSpacePartOn(.icon))
    }

    @Test("the card sits under Sides and walks its rows")
    func wiring() throws {
        let settings = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
        func squashed(_ path: String) throws -> String {
            try SourceScan.strippedSource(
                at: settings.appendingPathComponent(path)
            ).filter { !$0.isWhitespace }
        }
        #expect(
            try squashed("Sections/KiwiHubSection.swift").contains(
                "KiwiHubSidesCard(model:model)"
                    + "DesktopOverviewCard(model:model)"
                    + "SpaceOverviewCard(model:model)"
                    + "ClipboardHistoryCard(model:model)"
            )
        )
        let card = try squashed(
            "Components/KiwiHub/DesktopOverviewCard.swift"
        )
        for needle in [
            "ForEach(KiwiHubRowOrder.overview,id:\\.id){row($0)}",
            "SettingsCatalog.kiwiHub.spaceIcons,key:key,part:.icon,",
            "SettingsCatalog.kiwiHub.layoutSymbols,key:key,part:.layout,",
            "isSideOn:model.isKiwiHubSideOn(.spaces)",
            "disabled:inertReason(key)!=nil",
        ] {
            #expect(card.contains(needle), Comment(rawValue: needle))
        }
    }

    // MARK: - The row

    /// The last inked column of the row's left half, in pixels at 2x:
    /// the right edge of the shown Space's capsule.
    private func inkWidth(
        _ parts: Set<KiwiHubSpacePart>,
        icon: SpaceGlyph?
    ) throws -> Int {
        let overview = DesktopOverview(
            screens: [
                DesktopsStateTests.screen([
                    DesktopOverview.SpaceLine(
                        space: "3",
                        icon: icon,
                        mode: .bsp,
                        isShown: true,
                        marker: nil,
                        windows: [DesktopsStateTests.window(1, "A")],
                        lastFocused: nil
                    )
                ])
            ],
            yours: nil,
            spaceParts: parts
        )
        let geometry = DesktopsGeometry(
            overview: overview,
            width: 260,
            cap: DesktopsStateTests.cap
        )
        let view = DesktopLineView(
            state: DesktopsState(overview: overview, geometry: geometry),
            place: DesktopsPlace(screen: 0, line: 0),
            geometry: geometry,
            icons: [:],
            onPlace: { _, _, _ in },
            onWindow: { _, _, _, _ in },
            onMore: { _, _ in },
            onDrop: { _, _ in },
            onMoveToLineup: { _, _ in },
            pointer: DesktopsPointer(input: JumpInput())
        )
        .frame(width: 224)
        .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let bitmap = NSBitmapImageRep(
            cgImage: try #require(renderer.cgImage)
        )
        let row = bitmap.pixelsHigh / 2
        let selected = try #require(bitmap.colorAt(x: 4, y: 12))
        let last = (0..<bitmap.pixelsWide / 2).last { x in
            guard let pixel = bitmap.colorAt(x: x, y: row) else {
                return false
            }
            return abs(
                pixel.brightnessComponent - selected.brightnessComponent
            )
                > 0.2
        }
        return try #require(last)
    }

    @Test("a row draws the parts that are on, and no gap for a missing icon")
    func rowDrawsTheParts() throws {
        let tile = 2 * Int(SpaceIconTile.side + 4)
        let icon = SpaceGlyph.text("1", tinted: true)
        let bare = try inkWidth([], icon: icon)
        #expect(try inkWidth([.icon], icon: icon) == bare + tile)
        #expect(try inkWidth([.icon], icon: nil) == bare)
        let layout = try inkWidth([.layout], icon: icon)
        #expect(layout > bare)
        #expect(try inkWidth([.layout, .icon], icon: icon) == layout + tile)
    }

    @Test(
        "an icon stays inside its tile",
        arguments: [
            SpaceGlyph.symbol("person.3.sequence.fill"),
            .symbol("textformat.abc"), .text("ABCDE", tinted: true),
        ]
    )
    func tileHoldsItsIcon(glyph: SpaceGlyph) throws {
        let margin = 10
        let renderer = ImageRenderer(
            content: SpaceIconTile(glyph: glyph, ink: AnyShapeStyle(.black))
                .padding(CGFloat(margin))
        )
        renderer.scale = 2
        let bitmap = NSBitmapImageRep(
            cgImage: try #require(renderer.cgImage)
        )
        let inked = (0..<bitmap.pixelsWide).filter { x in
            (0..<bitmap.pixelsHigh).contains {
                (bitmap.colorAt(x: x, y: $0)?.alphaComponent ?? 0) > 0.05
            }
        }
        #expect(inked.first == 2 * margin)
        #expect(inked.last == 2 * (margin + Int(SpaceIconTile.side)) - 1)
    }
}
