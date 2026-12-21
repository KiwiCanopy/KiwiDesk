import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// **KiwiHub and the cue plates wear the Fill under the toggle —
/// on glass where KiwiHub's Liquid Glass leaf draws, flat over the
/// material where it does not — and their panels wear the rim on
/// glass alone** (#2569 ▸ Ruling and its amendment). The value is
/// `PanelGlass`; the wiring no behavioural test can reach — which
/// view draws through it, which panel wears the rim — is needled
/// on its use sites.
@Suite("KiwiHub and cue plate glass (#2569)")
@MainActor
struct PanelGlassTests {
    private static let gui = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk")

    private static func source(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: gui.appendingPathComponent(path)
        )
    }

    /// KiwiHub's paint on `glass`, with the inks the chrome resolves.
    private static func paint(_ glass: PanelGlass) -> KiwiHubPaint {
        KiwiHubPaint.of(
            glass,
            ink: glass.shelf?.panelInk(increaseContrast: false),
            tint: nil,
            increaseContrast: false
        )
    }

    @Test(
        "The toggle picks clear glass with the Fill",
        arguments: [true, false]
    )
    func togglePicksTheGlass(tinted: Bool) throws {
        var settings = TilingSettings()
        settings.kiwishelf.tintHubAndPlates = tinted
        try #require(GlassChromeVariant.drawable, "no glass below 26")
        let glass = PanelGlass(settings: settings)
        #expect((glass.shelf != nil) == tinted)
        #expect(glass.variant == (tinted ? .clear : .regular))
        #expect(glass.wearsActiveLook == tinted)
    }

    /// Reduce transparency draws the fallback, where the Fill is
    /// opaque over the material and the inks and paint stay, live.
    @Test("Reduce transparency moves the Fill onto the material")
    func reduceTransparencyMovesTheFill() throws {
        try #require(GlassChromeVariant.drawable, "no glass below 26")
        var settings = TilingSettings()
        settings.kiwishelf.tintHubAndPlates = true
        let glass = PanelGlass(settings: settings)
        #expect(glass.ground(reduceTransparency: false) == .glass)
        let reduced = try #require(
            glass.ground(reduceTransparency: true).frost
        )
        #expect(reduced.alpha == 1)
        #expect(Self.paint(glass).tinted)
        // A leaf turned off after the read draws the material too,
        // at the Fill's own alpha.
        var off = glass
        off.enabled = false
        let frost = try #require(off.ground(reduceTransparency: false).frost)
        #expect(frost.alpha < 1)
    }

    @Test(
        "The plates follow KiwiHub's Liquid Glass leaf",
        arguments: [true, false]
    )
    func followsTheLeaf(on: Bool) {
        var settings = TilingSettings()
        settings.shortcutPanelLiquidGlass = on
        #expect(PanelGlass(settings: settings).enabled == on)
    }

    /// KiwiHub's leaf off keeps KiwiHub and the cues tinted, flat
    /// over the material, with no rim: the rim is glass's finish.
    @Test("KiwiHub's glass off wears the Fill over the material")
    func leafOffWearsTheFillFlat() {
        var settings = TilingSettings()
        settings.kiwishelf.tintHubAndPlates = true
        settings.shortcutPanelLiquidGlass = false
        let glass = PanelGlass(settings: settings)
        #expect(glass.ground(reduceTransparency: false).frost != nil)
        #expect(!glass.wearsActiveLook)
        #expect(Self.paint(glass).tinted)
        // Flat: the fade's paint is minted on glass alone.
        let ground = glass.ground(reduceTransparency: false)
        #expect(glass.paint(on: ground, increaseContrast: false) == nil)
        #expect(glass.paint(on: .untinted, increaseContrast: false) == nil)
        // The toggle off is the untinted material.
        settings.kiwishelf.tintHubAndPlates = false
        #expect(
            PanelGlass(settings: settings).ground(reduceTransparency: false)
                == .untinted
        )
    }

    /// A Fill without colour leaves KiwiHub and the cues untinted,
    /// as the toggle off does (#2569 ▸ "No Colour").
    @Test("No colour falls back to the untinted panel")
    func noColourFallsBack() {
        var settings = TilingSettings()
        settings.kiwishelf.tintHubAndPlates = true
        settings.kiwishelf.fillColor = "#14201C00"
        #expect(PanelGlass(settings: settings).shelf == nil)
        #expect(!Self.paint(PanelGlass(settings: settings)).tinted)
    }

    /// What the chrome draws over the material: the Fill at its own
    /// alpha, and the scheme its lightness decides.
    @Test(
        "The frost draws the Fill's alpha and scheme",
        arguments: [("#14201CB3", true), ("#F2F2F7B3", false)]
    )
    func frostDrawsTheFill(hex: String, dark: Bool) throws {
        var shelf = KiwiShelf()
        shelf.fillColor = hex
        let frost = try #require(shelf.frostFill(opaque: false))
        #expect(frost.scheme == (dark ? .dark : .light))
        let drawn = try #require(NSColor(frost.color).usingColorSpace(.sRGB))
        #expect(abs(drawn.alphaComponent - 0xB3 / 255.0) < 0.01)
        #expect(abs(drawn.redComponent - frost.red) < 0.01)
    }

    @Test("Every cue view and KiwiHub draw through the panel glass")
    func surfacesDrawThroughIt() throws {
        for path in [
            "CuePlate/SpaceCueView.swift", "CuePlate/DesktopCueView.swift",
            "CuePlate/ModeCueView.swift", "Jump/JumpPanelView.swift",
        ] {
            let body = try Self.source(path)
            #expect(body.contains(".panelGlassChrome("), "\(path)")
            #expect(!body.contains(".glassChrome("), "\(path)")
            #expect(!body.contains("enabled: true"), "\(path)")
        }
        let view = try Self.source("CuePlate/CuePlateModel.swift")
        for cue in ["DesktopCueView", "ModeCueView", "SpaceCueView"] {
            #expect(
                view.contains("\(cue)(cue: cue, glass: model.glass)"),
                "\(cue)"
            )
        }
    }

    /// The tinted panel reads in the look's three inks; the
    /// untinted one keeps SwiftUI's hierarchy (#2569 ▸ Ruling).
    @Test("The panel chrome inks and tints the tinted panel")
    func chromeInksTheTintedPanel() throws {
        let chrome = try Self.source(
            "Settings/Components/Common/PanelGlass.swift"
        ).filter { !$0.isWhitespace }
        #expect(
            chrome.contains(
                "inked(content,ink).environment(\\.kiwiHubPaint,"
                    + "KiwiHubPaint.of(glass,ink:ink,tint:tint,"
                    + "increaseContrast:increased))"
                    + ".background{frost.map{shape.fill($0.color)}}"
                    + ".glassChrome("
            )
        )
        // One read of Increase Contrast resolves the inks for both.
        #expect(
            chrome.contains(
                "letink=glass.shelf?.panelInk(increaseContrast:increased)"
            )
        )
        #expect(
            chrome.contains(
                "content.foregroundStyle(Color(kiwiHex:ink.primary),"
                    + "Color(kiwiHex:ink.secondary),"
                    + "Color(kiwiHex:ink.tertiary))"
            )
        )
        #expect(chrome.contains("ifletink{"))
        // Reduce transparency read live, in the chrome itself.
        #expect(
            chrome.contains(
                "glass.ground(reduceTransparency:reduceTransparency)"
            )
        )
        #expect(
            chrome.contains(
                "glassChrome(in:shape,enabled:glass.enabled,"
                    + "variant:glass.variant,tint:"
            )
        )
        // One paint, minted once, lands as the chrome's tint and
        // KiwiHub's fade alike.
        #expect(
            chrome.contains(
                "lettint=glass.paint(on:ground,"
                    + "increaseContrast:increased)"
            )
        )
        #expect(chrome.contains("tint:tint,fallback:fallback)"))
        // The frost and its content take the Fill's scheme.
        #expect(
            chrome.contains(
                ".environment(\\.colorScheme,frost?.scheme??colorScheme)"
            )
        )
        #expect(chrome.occurrences(of: "GlassTint.paint(") == 1)
    }

    @Test("The cue panel wears the rim the glass asks for")
    func cuePanelWearsTheRim() throws {
        let controller = try Self.source("CuePlate/CuePlateController.swift")
        #expect(controller.contains("ActiveGlassPanel("))
        #expect(
            controller.contains(
                "wearsActiveLook = glass.enabled && glass.wearsActiveLook"
            )
        )
        #expect(controller.contains("model.glass = glass"))
        let delegate = try Self.source("AppDelegate+CuePlate.swift")
        #expect(
            delegate.components(
                separatedBy:
                    "glass: PanelGlass(settings: self.core.tiler.settings)"
            ).count - 1 == 3
        )
    }

    /// KiwiHub's selection and hover take the shelf's colours under
    /// the toggle and keep kiwi green off it (#2569 ▸ Ruling).
    @Test("KiwiHub's selection follows the toggle", arguments: [true, false])
    func selectionFollowsTheToggle(tinted: Bool) throws {
        var settings = TilingSettings()
        settings.kiwishelf.tintHubAndPlates = tinted
        try #require(GlassChromeVariant.drawable, "no glass below 26")
        let paint = Self.paint(PanelGlass(settings: settings))
        #expect(paint.tinted == tinted)
        // A selected item's every level takes its own ink only
        // under the toggle (#2569).
        #expect(
            (paint.rowInk(selected: true, lifted: false) != nil) == tinted
        )
        #expect(paint.rowInk(selected: false, lifted: false) == nil)
    }
}
