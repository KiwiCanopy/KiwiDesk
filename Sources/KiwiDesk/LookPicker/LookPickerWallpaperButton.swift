import KiwiDeskCore
import SwiftUI

/// "Wear with Wallpaper" under a shipped look's key hint (#3977): what
/// ⌥↩ does, since ↩ leaves the wallpaper alone, and below it what a
/// press does to the wallpaper. It takes the caption's ink and stands in
/// its shade.
struct LookPickerWallpaperButton: View {
    @ObservedObject var model: LookPickerModel
    let own: LookOwnWallpaper
    @State private var hovered = false

    var body: some View {
        VStack(spacing: Self.lineGap) {
            Button {
                model.handle(.wearWithWallpaper, repeated: false)
            } label: {
                HStack(spacing: 8) {
                    Text(label).fontWeight(.semibold)
                    Text(verbatim: "⌥↩").accessibilityHidden(true)
                }
                .font(.system(size: 15))
                .padding(.horizontal, 14)
                .frame(height: Self.height)
                .background(.foreground.opacity(hovered ? 0.1 : 0), in: shape)
                .overlay(shape.strokeBorder(.foreground.opacity(0.7)))
                .contentShape(shape)
            }
            .buttonStyle(.plain)
            .focusable(false)
            // A press while drawing does nothing, and the button dims
            // only once the drawing runs long, so a quick one never
            // flashes it (#3977 ▸ Ruling 2026-12-18).
            .opacity(model.drawingShown ? Self.dimmed : 1)
            .onHover { hovered = $0 && model.phase == .browsing }
            .accessibilityRespondsToUserInteraction(model.phase != .drawing)
            .accessibilityHint(LookPickerText.replacesWallpaper)
            .accessibilityValue(line)
            Text(line)
                .font(.system(size: 13, weight: .medium))
                // A long sentence or name shrinks, then loses its middle.
                .lineLimit(1)
                .minimumScaleFactor(Self.noteShrink)
                .truncationMode(.middle)
                .frame(
                    maxWidth: LookCaptionSeat.lineWidth,
                    minHeight: Self.lineHeight,
                    maxHeight: Self.lineHeight
                )
                .accessibilityHidden(true)
        }
        .padding(.top, Self.gap)
    }

    private var shape: Capsule { Capsule() }

    private var label: String {
        model.drawingShown
            ? LookWallpaperDrawingCue.label : LookPickerText.wearWithWallpaper
    }

    private var line: String {
        LookPickerText.ownWallpaper(own, failure: model.drawingFailure)
    }

    nonisolated static let gap: CGFloat = 2
    nonisolated static let height: CGFloat = 26
    nonisolated static let lineGap: CGFloat = 2
    nonisolated static let lineHeight: CGFloat = 16
    nonisolated static let noteShrink: CGFloat = 0.8
    nonisolated static let dimmed: Double = 0.5
    /// What it adds below the key hint.
    nonisolated static let depth = gap + height + lineGap + lineHeight
}
