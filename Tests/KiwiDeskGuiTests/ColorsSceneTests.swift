import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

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

    /// The value handed in decides, never the Mac's own setting,
    /// which CI's runner has on.
    @Test(
        "the scene never re-reads the Mac's Reduce transparency",
        .enabled(if: GlassChromeVariant.drawable),
        arguments: [true, false]
    )
    func machineSettingIsNotRead(machine: Bool) {
        var settings = Self.settings(glass: true)
        settings.kiwishelf.tintHubAndPlates = true
        settings.shortcutPanelLiquidGlass = true
        LiquidGlassGate.pinning(reduce: machine) {
            let finish = Self.finish(settings)
            guard case .glass(.some) = finish.shelf else {
                Issue.record("the shelf lost its tint: \(finish.shelf)")
                return
            }
            guard case .glass(.some) = finish.hub else {
                Issue.record("KiwiHub lost its tint: \(finish.hub)")
                return
            }
        }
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
        var hardStep = 0
        var softStep = 0
        for ground in grounds {
            var finish = PaletteSceneFinish()
            finish.shelf = ground
            let scene = PaletteSceneThumbnail(
                palette: PaletteCatalog.defaultPalette(),
                scene: .panel(finish),
                drawsBorder: false,
                drawsSheen: 0
            )
            let renderer = ImageRenderer(content: scene.frame(width: 452))
            renderer.scale = 1
            let image = try #require(renderer.cgImage)
            #expect(image.height == Int(SettingsMetrics.colorsSceneHeight))
            // The disc's rim under the shelf: a hard step on the bare
            // desk, none through the glass.
            if ground == .bare { hardStep = Self.steepest(image) }
            if ground == .glass(nil) { softStep = Self.steepest(image) }
            pictures.insert(
                try #require(
                    NSBitmapImageRep(cgImage: image).tiffRepresentation
                )
            )
        }
        #expect(pictures.count == grounds.count)
        #expect(hardStep > 15, "bare: \(hardStep)")
        #expect(softStep * 2 < hardStep, "glass: \(softStep)")
    }

    /// The largest jump between neighbouring pixels on the shelf's
    /// middle line, across the trailing half of the desk disc and
    /// clear of the shelf's items.
    private static func steepest(_ image: CGImage) -> Int {
        let bitmap = NSBitmapImageRep(cgImage: image)
        let row = Int(
            PaletteSceneThumbnail.Panel.inset
                + PaletteSceneThumbnail.Panel.shelf / 2
        )
        let reds = (330..<380).map { x in
            let color = bitmap.colorAt(x: x, y: row)?
                .usingColorSpace(.sRGB)
            return Int((color?.redComponent ?? 0) * 255)
        }
        return zip(reds, reds.dropFirst()).map { abs($0 - $1) }.max() ?? 0
    }

    /// The Tint switch and KiwiHub's own leaf each reach its plate.
    @Test("KiwiHub's plate follows its tint and its glass")
    func hubFollowsItsSwitches() {
        var settings = Self.settings(glass: true)
        settings.kiwishelf.tintHubAndPlates = true
        settings.shortcutPanelLiquidGlass = false
        guard case .material(.some) = Self.finish(settings).hub else {
            Issue.record("the tinted plate lost its Fill")
            return
        }
        settings.kiwishelf.tintHubAndPlates = false
        #expect(Self.finish(settings).hub == .material(nil))
        guard GlassChromeVariant.drawable else { return }
        settings.shortcutPanelLiquidGlass = true
        #expect(Self.finish(settings).hub == .glass(nil))
        settings.kiwishelf.tintHubAndPlates = true
        guard case .glass(.some) = Self.finish(settings).hub else {
            Issue.record("the tinted glass lost its Fill")
            return
        }
    }
}
