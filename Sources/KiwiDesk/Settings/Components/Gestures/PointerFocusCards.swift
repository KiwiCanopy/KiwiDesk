import KiwiDeskCore
import SwiftUI

/// Focus follows the pointer (#1869), its rest time behind the
/// options row (#2379).
struct HoverFocusCard: View {
    @ObservedObject var model: SettingsModel

    /// Why the delay is out of play, the one answer behind the row's
    /// summary and its grey.
    private var reason: ShortcutsGates.InertReason? {
        ShortcutsGates(config: model.config)
            .inertReason(for: .behaviour(.mouseHoverFocusDelay))
    }

    var body: some View {
        let controls = SettingsCatalog.mouseTrackpad
        BehaviourCard(
            controls.hoverFocus,
            symbol: "cursorarrow.rays",
            summary: L(
                "shortcuts.gestures.hover_focus",
                "Rest the pointer on a window to focus it and bring "
                    + "it to the front."
            ),
            isOn: $model.config.settings.mouse.hoverFocus,
            help: Self.help,
            row: .init(
                drawer: controls.hoverFocusOptions,
                summary: Self.delayText(
                    model.config.settings.mouse.hoverFocusDelayMS
                ),
                offReason: reason == nil ? nil : Self.offReason
            )
        ) {
            delayRow.modifier(
                GreyOut(active: reason != nil, help: Self.offReason)
            )
        }
    }

    /// The options row above it says "Hover delay", so the stepper's
    /// own label is spoken alone.
    private var delayRow: some View {
        StepperRow(
            label: L("behavior.mouse.hover_focus_delay", "Hover delay"),
            value: $model.config.settings.mouse.hoverFocusDelayMS,
            in: Self.delayRange,
            step: 50,
            suffix: Self.milliseconds,
            labelHidden: true
        )
        .fixedSize()
        .searchAnchored(
            SettingsCatalog.mouseTrackpad.hoverFocusOptions.children
                .hoverFocusDelay
        )
    }

    /// Core's floor; the ceiling is the GUI's curated edge, Lua
    /// free to go past it.
    static var delayRange: ClosedRange<Int> {
        MouseSettings.hoverFocusDelayFloorMS...2000
    }

    static func delayText(_ milliseconds: Int) -> String {
        "\(milliseconds) \(Self.milliseconds)"
    }

    private static var milliseconds: String {
        L("behavior.mouse.milliseconds", "ms")
    }

    static var offReason: String {
        L(
            "behavior.mouse.hover_focus.off",
            "Turn on %1$@ to use the delay.",
            SettingsCatalog.mouseTrackpad.hoverFocus.text
        )
    }

    /// The one place it stands down that a user would not expect
    /// (#1869).
    static var help: String {
        L(
            "behavior.mouse.hover_focus.help",
            "In a scrolling layout, a window only partly on screen "
                + "isn't focused by resting on it, so the row never "
                + "moves under the pointer — click it, or its item in "
                + "the App Bar or Space Bar, to bring it in."
        )
    }
}

/// Pointer follows focus, a switch with no options.
struct PointerFollowsFocusCard: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        BehaviourCard(
            SettingsCatalog.mouseTrackpad.followsFocus,
            symbol: "cursorarrow.motionlines",
            summary: L(
                "shortcuts.gestures.follow_focus",
                "The pointer moves to the window that gets "
                    + "focus after a shortcut, a Space or app "
                    + "switch, or a closed window."
            ),
            isOn: $model.config.settings.mouse.followsFocus
        )
    }
}
