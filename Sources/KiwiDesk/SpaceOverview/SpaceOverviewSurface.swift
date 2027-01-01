import AppKit
import KiwiDeskCore

/// What a window without a picture is drawn on in the Space overview
/// (#4528): the desk's `CellPlateFill`, or the overview's own colours
/// where the Fill has none. The edge comes from the Fill too, never the
/// appearance: the default Fill is dark in both.
@MainActor
struct SpaceOverviewSurface {
    let fill: CGColor
    let ink: CGColor
    /// Tells two of them apart where they overlap.
    let edge: CGColor
    let wantsLightInk: Bool

    init(_ look: SpaceBarLook, paint: SpaceOverviewPaint) {
        guard let plate = CellPlateFill(hex: look.fillColor) else {
            fill = paint.panel
            ink = paint.ink
            edge = paint.panelEdge
            wantsLightInk =
                NSColor(cgColor: paint.panel)?.contrastingGlyph == .white
            return
        }
        fill = plate.color.cgColor
        ink = plate.ink.cgColor
        wantsLightInk = plate.wantsLightInk
        edge =
            plate.ink.withAlphaComponent(
                LiquidGlassGate.increasesContrast
                    ? 1 : wantsLightInk ? 0.45 : 0.5
            ).cgColor
    }

    /// `look` with nothing of what is beneath showing through its Fill;
    /// a Fill that is no colour is made readable by the chip.
    static func solid(_ look: SpaceBarLook) -> SpaceBarLook {
        guard let own = HexColor.parse(look.fillColor), own.alpha > 0 else {
            return look
        }
        var look = look
        look.shelf.fillColor = HexColor.RGBA(
            red: own.red,
            green: own.green,
            blue: own.blue,
            alpha: 1
        ).hexString()
        return look
    }
}
