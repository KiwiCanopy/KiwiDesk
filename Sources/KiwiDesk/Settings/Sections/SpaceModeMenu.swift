import KiwiDeskCore
import SwiftUI

/// A Space's layout menu, every layout (#123), each item drawn with
/// its layout's symbol (#2777): the Spaces page's pop-up, or —
/// handed a `face` — a menu whose face is that face, as Simple's
/// Space cards draw it. One item list, one write, one name.
struct SpaceModeMenu<Face: View>: View {
    @ObservedObject var model: SettingsModel
    let space: SpaceID
    private let width: CGFloat
    private let face: (() -> Face)?

    init(
        model: SettingsModel,
        space: SpaceID,
        @ViewBuilder face: @escaping () -> Face
    ) {
        self.model = model
        self.space = space
        self.width = SpaceRowFit.menuIdeal
        self.face = face
    }

    var body: some View {
        let hint = L("spaces.mode.help", "Layout mode for this Space")
        let value = binding.wrappedValue.displayName
        if let face {
            Menu {
                Picker("", selection: binding) { items }
                    .pickerStyle(.inline)
                    .labelsHidden()
            } label: {
                face()
            }
            // The button style draws the face whole, as the profile
            // chip's menu does; the face lifts itself.
            .menuStyle(.button)
            .buttonStyle(.plain)
            .neutralMenuLabel()
            .menuIndicator(.hidden)
            .help(hint)
            .accessibilityLabel(hint)
            .accessibilityValue(value)
        } else {
            Picker("", selection: binding) { items }
                .labelsHidden()
                // Explicit: the automatic style IS the pop-up on macOS
                // and takes the tint the same way, uncounted (#1502).
                .pickerStyle(.menu)
                .neutralMenuLabel()
                .controlSize(.large)
                .frame(width: width)
                .help(hint)
                .accessibilityLabel(hint)
                .accessibilityValue(value)
        }
    }

    /// Every layout, each with its symbol beside its name — the
    /// one the Space Bar and Simple's card face draw.
    private var items: some View {
        ForEach(LayoutMode.allCases, id: \.self) { mode in
            Label(mode.displayName, systemImage: mode.symbol)
                .tag(mode)
        }
    }

    /// The draft's mode, the default bsp stored as absent.
    private var binding: Binding<LayoutMode> {
        Binding(
            get: { model.config.spaceModes[space] ?? .bsp },
            set: { mode in
                model.config.spaceModes[space] =
                    mode == .bsp ? nil : mode
            }
        )
    }
}

extension SpaceModeMenu where Face == EmptyView {
    /// The Spaces page's pop-up, `width` its row's column.
    init(model: SettingsModel, space: SpaceID, width: CGFloat) {
        self.model = model
        self.space = space
        self.width = width
        self.face = nil
    }
}
