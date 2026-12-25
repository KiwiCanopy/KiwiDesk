import SwiftUI

/// `BarsScopeLocator`'s screens, drawn over the Screen or area picker
/// (#4152 ▸ lane 6). A picture only: the picker under it is the
/// control and says the same to VoiceOver.
struct BarsScopePicture: View {
    let layout: BarsScopeLocator.Layout

    static let canvas = CGSize(width: 280, height: 72)

    var body: some View {
        if !layout.panes.isEmpty {
            ZStack(alignment: .topLeading) {
                ForEach(layout.panes) { pane in
                    face(pane)
                        .frame(
                            width: pane.rect.width,
                            height: pane.rect.height
                        )
                        .offset(x: pane.rect.minX, y: pane.rect.minY)
                }
                ForEach(layout.outlined.indices, id: \.self) { index in
                    let rect = layout.outlined[index]
                    shape
                        .strokeBorder(SettingsTheme.accent, lineWidth: 2)
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: rect.minX, y: rect.minY)
                }
            }
            .frame(
                width: layout.size.width,
                height: layout.size.height,
                alignment: .topLeading
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: Self.canvas.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 3)
    }

    private func face(_ pane: BarsScopeLocator.Pane) -> some View {
        ZStack {
            shape.fill(pane.picked ? SettingsTheme.accent : .clear)
            shape.strokeBorder(
                pane.picked ? SettingsTheme.accent : SettingsTheme.ink3,
                lineWidth: 1.5
            )
            if pane.picked {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(SettingsTheme.accentInk)
            }
        }
    }
}
