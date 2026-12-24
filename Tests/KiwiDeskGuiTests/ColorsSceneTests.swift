import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The live scene of Colors & glass shows the Fill, the glass and
/// Reduce transparency as they are set (#4152 ▸ Ruling 13), which its
/// colour roles alone cannot say. The glass clauses need a Mac that
/// can draw it.
@MainActor
@Suite("Colors & glass scene (#4152)")
struct ColorsSceneTests {
    private static func finish(
        _ settings: TilingSettings,
        reduced: Bool = false
    ) -> PaletteSceneFinish {
        PaletteSceneFinish(
            settings: settings,
            reduceTransparency: reduced,
            increaseContrast: false
        )
    }

    private static func settings(
        glass: Bool,
        fill: String = "#2E5A88B3"
    ) -> TilingSettings {
        var settings = TilingSettings()
        settings.kiwishelf.liquidGlass = glass
        settings.kiwishelf.fillColor = fill
        return settings
    }

    @Test("without glass the shelf takes the Fill, or nothing")
    func flatShelf() {
        #expect(
            Self.finish(Self.settings(glass: false)).shelf
                == .flat(opaque: false)
        )
        let clear = Self.settings(glass: false, fill: "#2E5A8800")
        #expect(Self.finish(clear).shelf == .bare)
    }

    @Test("Reduce transparency makes the shelf opaque and drops glass")
    func reducedShelf() {
        let reduced = Self.finish(Self.settings(glass: true), reduced: true)
        #expect(reduced.shelf == .flat(opaque: true))
        if case .glass = reduced.hub {
            Issue.record("KiwiHub kept its glass")
        }
    }

    @Test(
        "Liquid Glass reaches the shelf",
        .enabled(if: GlassChromeVariant.drawable)
    )
    func glassShelf() throws {
        guard
            case .glass(let paint) = Self.finish(Self.settings(glass: true))
                .shelf
        else {
            Issue.record("the shelf drew no glass")
            return
        }
        #expect(paint != nil)
    }

    /// Drawn, not only decided: each ground leaves its own picture.
    @Test("every ground draws a different shelf")
    func groundsDiffer() throws {
        let grounds: [PaletteSceneFinish.Ground] = [
            .bare, .flat(opaque: false), .flat(opaque: true), .glass(nil),
        ]
        var pictures: Set<Data> = []
        for ground in grounds {
            var finish = PaletteSceneFinish()
            finish.shelf = ground
            let scene = PaletteSceneThumbnail(
                palette: PaletteCatalog.defaultPalette(),
                scene: .panel,
                finish: finish,
                drawsBorder: false,
                drawsSheen: 0
            )
            let renderer = ImageRenderer(content: scene.frame(width: 452))
            renderer.scale = 1
            let image = try #require(renderer.cgImage)
            #expect(image.height == Int(SettingsMetrics.colorsSceneHeight))
            pictures.insert(
                try #require(
                    NSBitmapImageRep(cgImage: image).tiffRepresentation
                )
            )
        }
        #expect(pictures.count == grounds.count)
    }
}
