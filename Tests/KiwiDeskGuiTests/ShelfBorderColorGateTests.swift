import CoreGraphics
import Foundation
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The shelf border's colour row on Colors & glass (#1679):
/// greyed while the border is off, with its reason as a live link
/// to Bars beneath the grid — the #1310 shape — only while a bar
/// shows, since with none the card's header carries the reason.
@Suite("Shelf border colour gate")
@MainActor
struct ShelfBorderColorGateTests {
    private static func settings(
        border: Bool,
        barShows: Bool = true
    ) -> TilingSettings {
        var settings = TilingSettings()
        settings.kiwishelf.border = border
        settings.spaceBarStyle.visibility = barShows ? .always : .hidden
        settings.monocle.appBar.visibility = .hidden
        settings.scrolling.appBar.visibility = .hidden
        return settings
    }

    @Test("The row greys, and links, only while the border is off")
    func gateFollowsTheSwitch() {
        let off = ColorsAndGlassGates(settings: Self.settings(border: false))
        #expect(off.shelfBorderOff)
        #expect(off.needsOwnSentence(.kiwishelf(.borderColor)))
        let on = ColorsAndGlassGates(settings: Self.settings(border: true))
        #expect(!on.shelfBorderOff)
        #expect(on.verdict(for: .kiwishelf(.borderColor)) == nil)
    }

    /// A hidden bar's shortcut still shows it, so no bar value
    /// greys the shelf's colours: the border row keeps its own
    /// sentence with every bar hidden (#761).
    @Test("With every bar hidden the row keeps its own sentence")
    func hiddenBarsKeepTheLink() {
        let gates = ColorsAndGlassGates(
            settings: Self.settings(border: false, barShows: false)
        )
        #expect(gates.shelfBorderOff)
        #expect(gates.needsOwnSentence(.kiwishelf(.borderColor)))
    }

    /// One branch, one value (`CrossReferenceRowSlotTests`).
    @Test("The border row's prose places its link")
    func prosePlacesItsLink() {
        LocalizationManager.shared.select("en")
        defer { LocalizationManager.shared.select(nil) }
        #expect(
            ColorsAndGlassHelp.shelfBorderReference.contains(
                CrossReferenceRow.linkSlot
            )
        )
    }

    /// The render sites wire those values: the row's verdict
    /// greys on `shelfBorderOff`, and the link renders under the
    /// row's own-sentence verdict alone (#1857). Whitespace is
    /// squashed so a re-wrap cannot red it.
    @Test(
        "The row greys and the link renders on the gate's values",
        arguments: [
            (
                "ColorsAndGlassGates+Verdict.swift",
                "returnshelfBorderOff?ColorRowVerdict("
                    + "help:ColorsAndGlassHelp.shelfBorderOff,"
            ),
            (
                "BarColorCards.swift",
                "ifgates.needsOwnSentence(.kiwishelf(.borderColor)){"
                    + "CrossReferenceRow("
                    + "prose:ColorsAndGlassHelp.shelfBorderReference,"
            ),
        ]
    )
    func renderSitesTakeTheGate(file: String, needle: String) throws {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Colors"
            )
            .appendingPathComponent(file)
        let source = try SourceScan.strippedSource(at: url)
            .filter { !$0.isWhitespace }
        let pieces = source.components(separatedBy: needle)
        #expect(pieces.count - 1 == 1, "\(file)")
    }

    /// The census gate names the switch, so a search hit and the
    /// diff narrate the row as the border's.
    @Test("The census gates the colour and the width on the switch")
    func censusGates() {
        let gated = SettingKey.kiwishelf(.border)
        #expect(
            KiwiShelfKey.borderColor.placement.gate?.settings
                .contains(gated) == true
        )
        #expect(
            KiwiShelfKey.borderWidth.placement.gate?.settings
                == [gated]
        )
    }
}

/// The Bars preview draws the draft's border (#1679): both bars'
/// specs carry its width at the frame's scale — nothing while the
/// switch is off — and its colour.
@Suite("Shelf border in the Bars preview")
@MainActor
struct ShelfBorderPreviewTests {
    private static let scale: CGFloat = 1.8

    private static func tile(border: Bool) -> DeskBarsPicture {
        var settings = TilingSettings()
        settings.kiwishelf.border = border
        settings.kiwishelf.borderWidth = 3
        settings.kiwishelf.borderColor = "#1C1C1E"
        return DeskBarsPicture(
            settings: settings,
            pocketStands: false,
            scale: scale
        )
    }

    private static func specs(
        _ tile: DeskBarsPicture
    ) -> [DeskBarsPicture.BarSpec] {
        [
            tile.spaceSpec(tile.settings.spaceBarLook, vertical: false),
            tile.appSpec(
                tile.settings.appBarLook(
                    for: tile.settings.appBarHosts[0]
                ),
                vertical: false
            ),
        ]
    }

    @Test("Both bars' specs carry the draft's border")
    func specsFollowTheDraft() {
        let unit = DeskBarsPicture.indicatorPerPoint * Self.scale
        for spec in Self.specs(Self.tile(border: true)) {
            #expect(spec.borderWidth == 3 * unit)
            #expect(spec.borderColor == "#1C1C1E")
        }
    }

    @Test("A border switched off draws no stroke")
    func offDrawsNothing() {
        for spec in Self.specs(Self.tile(border: false)) {
            #expect(spec.borderWidth == 0)
        }
    }

    /// The edge the strips draw strokes the spec's border, and
    /// the hairline only while there is none.
    @Test("The plate edge strokes the spec's border")
    func edgeStrokesTheBorder() throws {
        let on = try #require(Self.specs(Self.tile(border: true)).first)
        let edge = try #require(PreviewPlateEdge(spec: on, corner: 4).border)
        #expect(edge.hex == on.borderColor)
        #expect(edge.width == on.borderWidth)
        let off = try #require(Self.specs(Self.tile(border: false)).first)
        #expect(PreviewPlateEdge(spec: off, corner: 4).border == nil)
    }

    /// An active outlined box's border stands down, as on the
    /// bar (#1924); an edge mark keeps it, and the hairline a
    /// border-less draft draws stays.
    @Test("An outlined box's preview edge stands its border down")
    func outlinedEdgeStandsDown() throws {
        let on = try #require(Self.specs(Self.tile(border: true)).first)
        func edge(
            _ spec: DeskBarsPicture.BarSpec,
            _ under: AppBarStyle.ActiveIndicator?
        ) -> PreviewPlateEdge {
            PreviewPlateEdge(spec: spec, corner: 4, under: under)
        }
        #expect(edge(on, .outline).standsDown)
        #expect(!edge(on, .edgeMark).standsDown)
        #expect(!edge(on, nil).standsDown)
        let off = try #require(Self.specs(Self.tile(border: false)).first)
        #expect(!edge(off, .outline).standsDown)
    }

    /// The boxed pip hands its edge the indicator it draws, and
    /// only while active; the plates draw none.
    @Test("The boxed pip hands its edge its own indicator")
    func pipHandsItsIndicator() throws {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
            .appendingPathComponent("Components/DeskPicture")
            .appendingPathComponent("BarStripView.swift")
        let source = try SourceScan.strippedSource(at: url)
        let needle = "under: item.active ? spec.indicator : nil"
        let hits = source.components(separatedBy: needle).count - 1
        #expect(hits == 1, "\(hits)")
        let anyUnder = source.components(separatedBy: "under:").count - 1
        #expect(anyUnder == 1, "a second edge takes an indicator")
    }

    /// The strips draw that edge on every plate and box they
    /// paint: the bar strip's plate and box, and the shelf strip's
    /// one plate; the pocket is the bare mark and paints no plate
    /// (#2776). A site that goes back to a bare hairline reds here.
    @Test(
        "Every preview plate and box takes the edge",
        arguments: [
            ("BarStripView.swift", 2),
            ("ShelfStripPreview.swift", 1),
        ]
    )
    func stripsTakeTheEdge(file: String, sites: Int) throws {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
            .appendingPathComponent("Components/DeskPicture")
            .appendingPathComponent(file)
        let source = try SourceScan.strippedSource(at: url)
        let pieces = source.components(separatedBy: "PreviewPlateEdge(")
        let count = pieces.count - 1
        #expect(count == sites, "\(file): \(count)")
    }

    /// The palette scene rims its bar plates in the palette's
    /// border colour only while the draft's switch is on.
    @Test("The palette scene's rim follows the switch")
    func sceneRimFollowsTheSwitch() throws {
        let palette = try #require(
            PaletteCatalog.bundled().first {
                $0.colors["kiwishelf.border_color"] != nil
            }
        )
        let on = PaletteSceneThumbnail(
            palette: palette,
            scene: .panel(PaletteSceneFinish()),
            drawsBorder: true,
            drawsSheen: 0
        )
        #expect(on.borderRim == on.color("kiwishelf.border_color"))
        let off = PaletteSceneThumbnail(
            palette: palette,
            scene: .panel(PaletteSceneFinish()),
            drawsBorder: false,
            drawsSheen: 0
        )
        #expect(off.borderRim == nil)
    }

    /// The rim is DRAWN, not only decided. The palette's border
    /// is a magenta nothing else in the scene uses. Rendered at
    /// 1x and read back as sRGB, the scene has a band of magenta
    /// pixels where the shelf is rimmed while the switch is on,
    /// and none while it is off. Counting the rim's own colour,
    /// not "any difference", keeps renderer noise out of it.
    @Test("The palette panel draws its rim only with the switch on")
    func sceneDrawsTheRim() throws {
        let on = try Self.rimPixels(drawsBorder: true)
        let off = try Self.rimPixels(drawsBorder: false)
        // One plate, rimmed 1.5 px wide round a 300 pt strip: over
        // 600 pixels, some of them blended.
        #expect(on > 500, "rim pixels with the switch on: \(on)")
        #expect(off == 0, "rim pixels with the switch off: \(off)")
    }

    private static let rimHex = "#FF00FF"

    /// How many pixels of the rendered panel scene read as the
    /// rim's magenta.
    private static func rimPixels(drawsBorder: Bool) throws -> Int {
        var colors = PaletteCatalog.defaultPalette().colors
        colors["kiwishelf.border_color"] = rimHex
        let renderer = ImageRenderer(
            content: PaletteSceneThumbnail(
                palette: ColorPalette(name: "", colors: colors),
                scene: .panel(PaletteSceneFinish()),
                drawsBorder: drawsBorder,
                drawsSheen: 0
            )
            .frame(width: 320)
        )
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        let width = image.width
        let height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard
                let context = CGContext(
                    data: buffer.baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width * 4,
                    space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast
                        .rawValue
                )
            else { return false }
            context.draw(
                image,
                in: CGRect(x: 0, y: 0, width: width, height: height)
            )
            return true
        }
        try #require(drawn)
        var count = 0
        for pixel in stride(from: 0, to: bytes.count, by: 4)
        where bytes[pixel] > 200 && bytes[pixel + 1] < 60
            && bytes[pixel + 2] > 200 && bytes[pixel + 3] > 200
        {
            count += 1
        }
        return count
    }

    /// Every scene hands the draft's switch in — the argument has
    /// no default, and this holds WHICH value each site reads.
    @Test(
        "Every palette scene reads the draft's border switch",
        arguments: [
            "Looks/ColorsScene.swift",
            "Looks/PaletteShelf.swift",
        ]
    )
    func scenesReadTheSwitch(file: String) throws {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components"
            )
            .appendingPathComponent(file)
        let source = try SourceScan.strippedSource(at: url)
        // The scene is handed the settings, the drawer the model.
        let reads = [
            "drawsBorder: settings.kiwishelf.border",
            "drawsBorder: model.config.settings.kiwishelf.border",
        ].map { source.components(separatedBy: $0).count - 1 }
        #expect(reads.reduce(0, +) == 1, "\(file)")
    }
}
