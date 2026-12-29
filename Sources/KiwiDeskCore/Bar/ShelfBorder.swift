import AppKit

/// The shelf's border (#1679): one stroke painter every surface
/// it rims calls — the plate, each box under Boxed, the Space
/// Bar's front-app chip and its lineup cell. The stroke is a
/// fill-less layer's own border, which CALayer draws inside the
/// bounds flush with the edge: on the plate's edge, never inset
/// from it.
enum ShelfBorder {
    /// What a rim sits on. Which of the two the shelf rims is
    /// decided here, from `KiwiShelf.drawsPlate`, never by a caller.
    enum Surface {
        /// The one plate under Plain.
        case plate
        /// An item's box, the front-app chip or the lineup cell,
        /// under Boxed.
        case box
    }

    /// Whether `shelf` rims `surface` at all: the plate while it
    /// draws one, a box while it draws boxes instead.
    static func rims(_ surface: Surface, on shelf: KiwiShelf) -> Bool {
        switch surface {
        case .plate: return shelf.drawsPlate
        case .box: return !shelf.drawsPlate
        }
    }

    /// Whether a box's rim stands down for the active indicator
    /// drawn over it (#1924): one that strokes the box's edge.
    static func yields(
        _ surface: Surface,
        to indicator: AppBarStyle.ActiveIndicator?
    ) -> Bool {
        surface == .box && indicator?.strokesBoxEdge == true
    }

    /// Paints `view` as the border of the `surface` whose frame it
    /// already holds: `KiwiShelf.drawnBorderWidth` in the shelf's
    /// border colour on `cornerRadius`, hidden where the shelf
    /// does not rim that surface, the border is off, or the rim
    /// `yields` to `indicator` — the active indicator drawn over
    /// it, nil where none is. With `sheen` (#1644) the rim draws
    /// its ramp in place of the layer's flat stroke.
    @MainActor
    static func paint(
        _ view: SheenRimView,
        shelf: KiwiShelf,
        surface: Surface,
        under indicator: AppBarStyle.ActiveIndicator?,
        cornerRadius: CGFloat,
        sheen: CGFloat
    ) {
        let drawn =
            rims(surface, on: shelf)
            && !yields(surface, to: indicator)
        let width = drawn ? shelf.drawnBorderWidth : 0
        view.wantsLayer = true
        view.isHidden = width == 0
        guard let layer = view.layer else { return }
        let ramp = sheen != 0 && width > 0
        layer.backgroundColor = nil
        layer.borderWidth = ramp ? 0 : width
        layer.borderColor =
            width > 0
            ? NSColor(kiwiHex: shelf.borderColor).cgColor : nil
        layer.cornerRadius = cornerRadius
        view.paint =
            ramp
            ? SheenRimView.Paint(
                hex: shelf.borderColor,
                width: width,
                strength: sheen
            )
            : nil
    }

    /// A border view: layer-backed, fill-less, blind to the
    /// pointer so the surface beneath keeps its clicks.
    @MainActor
    static func make() -> SheenRimView {
        let view = PassThroughView()
        view.wantsLayer = true
        view.isHidden = true
        return view
    }

    /// A box's border an item seats above its glass (#2595).
    @MainActor
    static func makeSeated() -> SeatedRim {
        let view = SeatedRim()
        view.wantsLayer = true
        view.isHidden = true
        return view
    }

    /// Hit-tests to nothing: a rim above an item must not take
    /// the item's clicks, hover or drag.
    class PassThroughView: SheenRimView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    /// An item box's rim, riding the box's glass host while hosted.
    final class SeatedRim: PassThroughView, GlassBoxRider {}
}
