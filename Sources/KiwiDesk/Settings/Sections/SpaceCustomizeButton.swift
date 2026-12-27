import KiwiDeskCore
import SwiftUI

/// A Space row's Customize button (#2674), its rest fill held while
/// the Space's settings stand open under the row (#4152). Its badge counts the
/// Space's overrides; a Floating Space whose overrides all wait
/// for a tiling layout dims it (`OverrideCellState`, #678 8a).
struct SpaceCustomizeButton: View {
    @ObservedObject var model: SettingsModel
    let space: SpaceID
    /// Whether the settings are open; nil where they open on another
    /// page.
    var isOpen: Bool?
    let open: () -> Void

    var body: some View {
        let state = Self.state(of: space, in: model)
        Button(action: open) {
            Image(systemName: "slider.horizontal.3")
                .overlay(alignment: .topTrailing) {
                    OverrideCountBadge(state: state)
                        .offset(x: 5, y: -5)
                }
                .padding(.horizontal, 6)
        }
        .buttonStyle(.borderless)
        .iconHoverChip(resting: isOpen ?? false)
        .help(Self.label(space))
        .accessibilityLabel(Self.label(space))
        .accessibilityValue(Self.spokenValue(state, isOpen: isOpen))
    }

    static func label(_ space: SpaceID) -> String {
        L("spaces.customize.a11y", "Customize Space %1$@", space.raw)
    }

    /// The badge in words, then whether the settings are open.
    static func spokenValue(
        _ state: OverrideCellState,
        isOpen: Bool?
    ) -> String {
        let count = OverrideCountBadge.spokenValue(state)
        guard let isOpen else { return count }
        return "\(count), \(SettingsDisclosureState.spoken(isOpen))"
    }

    /// The badge's state for `space` in the draft.
    static func state(
        of space: SpaceID,
        in model: SettingsModel
    ) -> OverrideCellState {
        let settings = model.config.settings
        return OverrideCellState.resolve(
            count: settings.spaceOverrideCount(for: space),
            live: settings.floatingLiveOverrideCount(for: space),
            isFloating: (model.config.spaceModes[space] ?? .bsp) == .floating
        )
    }
}
