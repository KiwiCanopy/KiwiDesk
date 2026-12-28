import KiwiDeskCore
import SwiftUI

/// Toggle gating the controls in a dependent well under it (#171,
/// #233, #4152 ▸ Ruling 11).
struct AutoGatedGroup<Gated: View>: View {
    let title: String
    @Binding var isOn: Bool
    /// Optional caption explaining automatic source when gated control cannot.
    var caption: String? = nil
    /// The caption where it names a setting on another card, in
    /// place of `caption`.
    var linkedCaption: CrossReferenceRow? = nil
    /// Whether gated controls are inert; defaults to `isOn` (#520, #527).
    var gatedIsInert: Bool? = nil
    /// Reason string explaining why controls are disabled.
    var gatedHelp: String = ""
    @ViewBuilder let gated: Gated

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(title, isOn: $isOn)
            if let linkedCaption {
                linkedCaption.font(.caption)
            } else if let caption {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            DependentWell(
                greyed: gatedIsInert ?? isOn,
                help: gatedHelp
            ) {
                gated
            }
        }
    }
}

/// Disables inert controls and says why on hover (#171, #520). It
/// draws no dim of its own: macOS fades a disabled native control, and
/// what Settings draws fades through `DimsWhenDisabled` (#4432).
///
/// `help` is a HOVER fallback only, never the #94 affordance:
/// `.disabled` is cumulative, so a `HelpButton` inside the gated
/// content is dead — a block gate anchors a live `?` outside the
/// subtree (#527). And a "no tooltip" report is AppKit's default
/// tooltip delay until proven otherwise — `.disabled()` does NOT
/// suppress `.help()` (2026-08-03).
///
/// Do not re-add an `.accessibilityHint` beside the `.help()`:
/// written and BACKED OUT pending a live VoiceOver observation of
/// block-granularity hints (#678 Phase 4 pass 10; tracked issue).
struct GreyOut: ViewModifier {
    let active: Bool
    var help: String = ""

    func body(content: Content) -> some View {
        content
            .disabled(active)
            .help(active ? help : "")
    }
}

/// Binding adapter mapping numeric `0 = auto` sentinel to Bool toggle (#551).
enum AutoSentinel {
    static func binding(
        _ value: Binding<CGFloat>,
        restore: CGFloat
    ) -> Binding<Bool> {
        Binding(
            get: { value.wrappedValue == 0 },
            set: { value.wrappedValue = $0 ? 0 : restore }
        )
    }
}
