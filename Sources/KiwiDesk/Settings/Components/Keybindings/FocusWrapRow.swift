import KiwiDeskCore
import SwiftUI

/// Focus ▸ Wrap around (#2493, #3755): one menu row directly above the
/// direction keys it governs, in the shared setting row's shape
/// (#2670). Never greyed on one screen: a profile outlives a
/// docking, and This screen and All screens then simply act alike.
struct FocusWrapRow: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        ShortcutSettingRow(
            title: FocusWrapWords.title,
            help: FocusWrapWords.help,
            reach: { reach },
            control: { menu }
        )
    }

    private var menu: some View {
        Picker(FocusWrapWords.title, selection: $model.config.focusWrap) {
            ForEach(FocusWrap.allCases, id: \.self) {
                Text(FocusWrapWords.value($0)).tag($0)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .neutralMenuLabel()
        .controlSize(.regular)
        .fixedSize()
        .accessibilityLabel(FocusWrapWords.title)
        .accessibilityValue(FocusWrapWords.value(model.config.focusWrap))
    }

    @ViewBuilder private var reach: some View {
        if model.offersReachColumn, let reading = model.wrapReach() {
            RuleReachControl(
                model: model,
                family: .wrap,
                app: RuleReachTable<FocusWrap>.focusWrapKey,
                subject: FocusWrapWords.title,
                reading: reading,
                value: FocusWrapWords.value(model.config.focusWrap),
                compact: true
            )
        }
    }
}

/// What the Wrap around row is called and how its value reads — one
/// home for the row, the diff pill and the checklist.
@MainActor
enum FocusWrapWords {
    static var title: String {
        L("shortcuts.focus_wrap", "Wrap around")
    }

    static var help: String {
        L(
            "shortcuts.focus_wrap.help",
            "%1$@: past the last window, focus returns to the first "
                + "on the same screen. A swapped window goes to the "
                + "far end in %4$@ and %5$@ and along a track in %6$@, "
                + "and trades places with the window there otherwise. "
                + "%2$@: focus and a swapped window continue to the "
                + "next screen, and past the last screen back to the "
                + "first. "
                + "With one screen, both work the same. Either way, the "
                + "next and previous Space keys go round the screen's "
                + "Spaces, and “%3$@” stops them at the last one.",
            value(.thisScreen),
            value(.allScreens),
            value(.off),
            L("layout.scrolling.name", "Scrolling"),
            L("layout.monocle.name", "Monocle"),
            L("layout.track.name", "Track")
        )
    }

    static func value(_ mode: FocusWrap) -> String {
        switch mode {
        case .off: L("shortcuts.focus_wrap.off", "Off")
        case .thisScreen:
            L("shortcuts.focus_wrap.this_screen", "This screen")
        case .allScreens:
            L("shortcuts.focus_wrap.all_screens", "All screens")
        }
    }
}
