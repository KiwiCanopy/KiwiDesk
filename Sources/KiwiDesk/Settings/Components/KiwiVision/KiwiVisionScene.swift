import KiwiDeskCore
import SwiftUI

/// KiwiVision's picture (#2103), drawn in the schematic language:
/// the user's palette, gaps and focus ring. Every verdict is
/// Core's — the veil at the plate's own dim mapping, the softening
/// only where the plate's blur door draws, the windows in the
/// appearance the mode will show. The focused window and the menu
/// bar sit above the veil, as the plate sits under the ring. With
/// the wallpaper clear the veil goes on each hazed window instead,
/// so the desk and the gaps stay bright, as the plate's mask does.
/// The bottom-right window is a second document of the focused
/// app: hazed, or clear above the veil with "the current app's
/// other windows" on — the picture changes only in its haze.
struct KiwiVisionScene: View {
    /// The dim in percent, as stored.
    let dimPercent: Double
    let blurs: Bool
    /// Whether the wallpaper stays clear (#2103 ruling 17).
    var windowsOnly = false
    /// Whether the focused app's other windows stay clear.
    var clearApp = false
    let darkWindows: Bool
    let settings: TilingSettings

    /// The size it is laid out at, and the share it is drawn at: the
    /// head of a card holds at most 96 pt (#4152).
    private static let size = CGSize(width: 348, height: 218)
    private static let scale: CGFloat = 0.44
    static let drawn = CGSize(
        width: size.width * scale,
        height: size.height * scale
    )
    private static let menuBar: CGFloat = 6
    /// The ring's band before the scale, so it is drawn at the 1–4 pt
    /// every other picture has (`BorderPreviewScale`).
    static let ringBand: ClosedRange<CGFloat> = 1 / scale...4 / scale

    /// The plate's paint, `KiwiVisionPicture`'s (#2859); the
    /// veil stays black over either plate.
    @Environment(\.schematicPalette) private var resolved

    private var palette: SchematicPalette { resolved ?? .unresolved }

    private var veil: Double {
        VisionPlateDim.opacity(forDim: dimPercent / 100)
    }

    var body: some View {
        ZStack(alignment: .top) {
            palette.base
            grid(focusedLayer: false)
            SettingsTheme.visionVeil.opacity(windowsOnly ? 0 : veil)
            grid(focusedLayer: true)
            Rectangle()
                .fill(palette.ink.opacity(0.25))
                .frame(height: Self.menuBar)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(palette.frame, lineWidth: 1 / Self.scale)
        )
        .scaleEffect(Self.scale)
        .frame(width: Self.drawn.width, height: Self.drawn.height)
    }

    /// The 2×2 desk at the user's gaps; one pass draws the hazed
    /// windows, the other only the focused one, so the veil goes
    /// between them.
    private func grid(focusedLayer: Bool) -> some View {
        let gaps = settings.gaps(for: nil)
        let outer = gaps.outer
        let inner = gaps.inner
        let mini = GapPreviewScale.mini
        return VStack(spacing: mini(inner.vertical)) {
            HStack(spacing: mini(inner.horizontal)) {
                pane(.document, focused: true, layer: focusedLayer)
                pane(.browser, focused: false, layer: focusedLayer)
            }
            HStack(spacing: mini(inner.horizontal)) {
                pane(.chat, focused: false, layer: focusedLayer)
                pane(
                    .document,
                    focused: false,
                    clear: clearApp,
                    layer: focusedLayer
                )
            }
        }
        .padding(.top, Self.menuBar + mini(outer.top))
        .padding(.bottom, mini(outer.bottom))
        .padding(.leading, mini(outer.left))
        .padding(.trailing, mini(outer.right))
    }

    @ViewBuilder private func pane(
        _ kind: KiwiVisionWindow.Kind,
        focused: Bool,
        clear: Bool = false,
        layer: Bool
    ) -> some View {
        let hazed = !focused && !clear
        let window = KiwiVisionWindow(
            kind: kind,
            soft: hazed && blurs,
            accent: palette.focusMark
        )
        .environment(\.colorScheme, darkWindows ? .dark : .light)
        if hazed != layer {
            window.overlay {
                if hazed, windowsOnly {
                    SettingsTheme.visionVeil.opacity(veil)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                if focused, settings.borderStyle.enabled {
                    RoundedRectangle(cornerRadius: 4).strokeBorder(
                        palette.focusMark,
                        lineWidth: BorderPreviewScale.width(
                            settings.borderStyle.clampedWidth,
                            to: Self.ringBand
                        )
                    )
                }
            }
        } else {
            Color.clear
        }
    }
}
