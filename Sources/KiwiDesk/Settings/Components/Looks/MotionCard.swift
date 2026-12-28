import KiwiDeskCore
import SwiftUI

/// Animations settings card (#678). Moved whole from Behavior —
/// the census places every row in `.coloursAndMotion`, and a
/// card split across two destinations is a half-rendered area
/// the parity guard cannot see. "Motion" in this type's NAME is
/// frozen while the noun is "animation" (#1017, scoped to
/// labels — a census re-key has its own blast radius): prose
/// naming what is on screen says "the Animations card", and
/// *motion* survives only quoting Apple's "Reduce Motion".
struct MotionCard: View {
    @ObservedObject var model: SettingsModel
    /// macOS Reduce Motion forces animations off system-wide (#171).
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var moreExpanded = false

    var body: some View {
        // Section header help provides the gate anchor (#527).
        SettingsSection(
            SettingsCatalog.colors.motionCard,
            caption: caption,
            help: reduceMotion ? reduceMotionHelp : nil
        ) {
            VStack(alignment: .leading, spacing: 8) {
                // A whole card an OS switch greys says so in a box
                // with its one fix, beside the header's `?` (owner
                // ruling, 2026-10-21).
                if reduceMotion { Self.reduceMotionBox }
                // Reduce Motion greys the CONTENT, never the
                // header, so the `?` stays a live #527 anchor —
                // the `.motion` container's `.runtime` census
                // gate (#171) — per row, less the census's
                // exemption; parallel `GreyOut`s, never nested
                // (gui.md).
                ForEach(ColorsRowOrder.motionAtRest, id: \.id) { key in
                    row(for: key).modifier(GreyOut(active: greyed(key)))
                }
                disclosure
                // Signposts stay outside the Reduce Motion gate
                // (#171; `LinkedCaption`).
                VStack(alignment: .leading, spacing: 2) {
                    Self.scrollingXref
                    CrossReferenceRow(
                        prose: Self.barsXrefProse,
                        // The destination's own title, which is the
                        // card's.
                        linkTitle: SettingsDestination.bars.title,
                        destination: .bars
                    )
                }
            }
        }
    }

    /// Whether `key` greys: the card's Reduce Motion gate, less any
    /// row the census exempts, else the row's own gate; one `GreyOut`
    /// per row, never nested (gui.md).
    private func greyed(_ key: SettingKey) -> Bool {
        if reduceMotion { return !key.placement.exemptFromContainerGate }
        return gates.inertReason(for: key) != nil
    }

    private var gates: AnimationsGates {
        AnimationsGates(
            settings: model.config.settings,
            animationsOff: model.appWide.animationReduceMotion
        )
    }

    /// Its rows grey, never the drawer, so it opens at any time.
    private var disclosure: some View {
        SettingsDisclosure(
            SettingsCatalog.colors.motionMore,
            isExpanded: $moreExpanded,
            scrollHoisted: true,
            summary: reduceMotion ? nil : Self.summary(gates)
        ) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(ColorsRowOrder.motionMore, id: \.id) { key in
                    row(for: key).modifier(GreyOut(active: greyed(key)))
                    // Once, under the switch the four rows wait on.
                    if key == .colours(.animationsMaster) {
                        NeedsCaption(
                            text: reduceMotion
                                ? nil : Self.needsMaster(gates)
                        )
                    }
                }
            }
        }
    }

    /// The shut drawer's reading: none while the preset is Off, whose
    /// box above says so.
    static func summary(_ gates: AnimationsGates) -> String? {
        guard !gates.animationsOff else { return nil }
        let toggles = AnimationSettings.masterToggles
        let on = toggles.filter { gates.settings.animations[keyPath: $0] }
        if on.isEmpty { return L("diff.value.off", "Off") }
        if on.count == toggles.count { return L("diff.value.on", "On") }
        return L(
            "animations.more.summary.partial",
            "On: %1$d of %2$d",
            on.count,
            toggles.count
        )
    }

    /// "Needs Animate windows", while that switch alone leaves the
    /// four rows under it idle.
    static func needsMaster(_ gates: AnimationsGates) -> String? {
        let first = SettingKey.colours(.animationsOnWindowResize)
        return gates.inertReason(for: first)
            .flatMap(AnimationsGateHelp.sentence)
    }

    static var masterLabel: String {
        L("behavior.animations.master", "Animate windows")
    }

    @ViewBuilder private func row(
        for key: SettingKey
    ) -> some View {
        switch key {
        case .colours(let k):
            motionRow(k)
        default:
            let _ = assertionFailure(
                "unrendered Animations census key: \(key.id)"
            )
            EmptyView()
        }
    }

    /// Master switch over per-event animation toggles; excludes scrolling.
    var animationsMasterBinding: Binding<Bool> {
        Binding(
            get: {
                model.config.settings.animations.anyEnabled
            },
            set: { on in
                let defaults = AnimationSettings()
                var a = model.config.settings.animations
                for toggle in AnimationSettings.masterToggles {
                    a[keyPath: toggle] = on ? defaults[keyPath: toggle] : false
                }
                model.config.settings.animations = a
            }
        )
    }

    /// Lands on Layout Defaults with Scrolling picked (#4388).
    static var scrollingXref: CrossReferenceRow {
        CrossReferenceRow(
            prose: Self.scrollingXrefProse,
            linkTitle: L(
                "behavior.animations.scrolling_xref_link",
                "Layout Defaults ▸ Scrolling"
            ),
            destination: .layoutDefaults,
            row: SettingsCatalog.layoutMode(.scrolling)
        )
    }

    /// Static string for slot verification (`CrossReferenceRowSlotTests`,
    /// `CrossReferenceRow.linkSlot`, `LayoutSchematicCountTests`).
    static var scrollingXrefProse: String {
        L(
            "behavior.animations.scrolling_xref",
            "Scrolling-layout focus shifts have their own "
                + "toggle in %1$@.",
            CrossReferenceRow.linkSlot
        )
    }

    /// The bars' reveal and expand moved to their own card (owner
    /// ruling, 2026-10-21).
    static var barsXrefProse: String {
        L(
            "behavior.animations.bars_xref",
            "The bars' animations are in %1$@.",
            CrossReferenceRow.linkSlot
        )
    }

    /// macOS Reduce Motion's box with its one fix, which Simple's
    /// Animations card draws too (#3238).
    static var reduceMotionBox: some View {
        WarningBox(text: reduceMotionWarning, accessoryBelow: true) {
            Button(openAccessibilityTitle) { openAccessibilityDisplay() }
                .settingsActionButton()
        }
    }

    static var reduceMotionWarning: String {
        L(
            "behavior.animations.reduce_motion.warning",
            "Reduce Motion is on in System Settings, so window "
                + "animations don't play."
        )
    }

    static var openAccessibilityTitle: String {
        L(
            "behavior.animations.reduce_motion.open",
            "Open Accessibility Settings"
        )
    }

    /// System Settings ▸ Accessibility, where Reduce Motion lives;
    /// no sub-pane anchor, which moves between releases.
    static let accessibilityPane = URL(
        string: "x-apple.systempreferences:"
            + "com.apple.Accessibility-Settings.extension"
    )!

    @MainActor static func openAccessibilityDisplay() {
        MacSettingRead.openPane(accessibilityPane)
    }

    private var caption: String {
        L(
            "motion.caption",
            "How windows move into place."
        )
    }

    private var reduceMotionHelp: String {
        L(
            "behavior.animations.reduce_motion.help",
            "System Settings ▸ Accessibility ▸ Reduce "
                + "Motion is on, so window animations stay off "
                + "regardless of these settings."
        )
    }
}
