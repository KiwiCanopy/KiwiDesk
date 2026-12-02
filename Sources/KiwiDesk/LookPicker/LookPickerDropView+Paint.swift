import AppKit
import QuartzCore
import SwiftUI

/// The drop's glass (#3777, ui-designer and owner 2026-12-02): seen
/// by its edges, so it reads on a card's near-white windows and on
/// any wallpaper — a near-clear body darkening to its edge, a faint
/// dark outer rim, a light inner rim, a hard highlight and glint and
/// a soft shadow; the ripple a light line in a soft dark halo.
extension LookPickerDropView {
    func paint() {
        let ink = NSColor(SettingsTheme.plateInk)
        let deep = NSColor(SettingsTheme.dropDeep)
        let bounds = CGRect(
            origin: .zero,
            size: CGSize(width: Self.size, height: Self.height)
        )
        drop.bounds = bounds
        // Scaled about its bottom, as it lands on it.
        drop.anchorPoint = CGPoint(x: 0.5, y: 0)
        drop.shadowPath = CGPath(ellipseIn: bounds, transform: nil)
        drop.shadowColor = deep.cgColor
        drop.shadowOpacity = 0.3
        drop.shadowRadius = 5
        drop.shadowOffset = CGSize(width: 0, height: -3)
        body.frame = bounds
        body.type = .radial
        // Unflipped: (0.5, 0.45) from the top, reaching the edge.
        body.startPoint = CGPoint(x: 0.5, y: 0.55)
        body.endPoint = CGPoint(x: 1.05, y: 0)
        body.locations = [0, 0.55, 0.82, 1]
        outline.path = CGPath(ellipseIn: bounds, transform: nil)
        body.mask = outline
        for (layer, inset) in [(rim, 0.5), (innerRim, 2.0)] {
            layer.path = CGPath(
                ellipseIn: bounds.insetBy(dx: inset, dy: inset),
                transform: nil
            )
            layer.fillColor = nil
        }
        innerRim.strokeColor = ink.withAlphaComponent(0.7).cgColor
        innerRim.lineWidth = 1
        highlight.path = Self.oval(
            CGSize(width: 8, height: 13),
            at: CGPoint(x: 0.32, y: 0.73),
            in: bounds,
            turn: 28
        )
        highlight.fillColor = ink.withAlphaComponent(0.95).cgColor
        glint.path = Self.oval(
            CGSize(width: 5, height: 3),
            at: CGPoint(x: 0.66, y: 0.18),
            in: bounds,
            turn: 0
        )
        glint.fillColor = ink.withAlphaComponent(0.55).cgColor
        for layer in [body, rim, innerRim, highlight, glint] {
            drop.addSublayer(layer)
        }
        ripple.fillColor = nil
        ripple.strokeColor = ink.withAlphaComponent(0.95).cgColor
        ripple.lineWidth = 2
        // One halo both sides of the line, on any ground.
        ripple.shadowColor = deep.cgColor
        ripple.shadowOpacity = 0.3
        ripple.shadowRadius = 4
        ripple.shadowOffset = .zero
        layer?.addSublayer(ripple)
        layer?.addSublayer(drop)
        drop.opacity = 0
        ripple.opacity = 0
        paintRims(increaseContrast: false)
    }

    /// The outline's strength: under Increase Contrast the outer rim
    /// and the body's edge darken and the inner rim brightens.
    func paintRims(increaseContrast: Bool) {
        let ink = NSColor(SettingsTheme.plateInk)
        let deep = NSColor(SettingsTheme.dropDeep)
        Self.still {
            rim.strokeColor =
                deep.withAlphaComponent(increaseContrast ? 0.45 : 0.15)
                .cgColor
            rim.lineWidth = increaseContrast ? 1.5 : 1
            innerRim.strokeColor =
                ink.withAlphaComponent(increaseContrast ? 0.9 : 0.7).cgColor
            body.colors = [
                ink.withAlphaComponent(0.06),
                NSColor(SettingsTheme.dropBody).withAlphaComponent(0.2),
                NSColor(SettingsTheme.dropEdge).withAlphaComponent(0.19),
                deep.withAlphaComponent(increaseContrast ? 0.5 : 0.32),
            ].map(\.cgColor)
        }
    }

    /// A `size` oval centred at the unit point `at` of `rect`,
    /// unflipped, turned `turn` degrees anticlockwise.
    private static func oval(
        _ size: CGSize,
        at unit: CGPoint,
        in rect: CGRect,
        turn: CGFloat
    ) -> CGPath {
        let centre = CGPoint(
            x: rect.width * unit.x,
            y: rect.height * unit.y
        )
        var transform = CGAffineTransform(
            translationX: centre.x,
            y: centre.y
        )
        .rotated(by: turn * .pi / 180)
        return CGPath(
            ellipseIn: CGRect(
                x: -size.width / 2,
                y: -size.height / 2,
                width: size.width,
                height: size.height
            ),
            transform: &transform
        )
    }
}
