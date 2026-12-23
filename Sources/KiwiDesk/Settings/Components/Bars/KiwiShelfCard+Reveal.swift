import KiwiDeskCore
import SwiftUI

/// How an Auto or Hidden bar comes onto its empty edge (#2497):
/// in the Show group under Handle thickness, greyed with its
/// sentence while no bar ever hides, as `BarsGates` answers it
/// (owner ruling, 2026-10-21), and under KiwiDesk's Off (#3471).
extension KiwiShelfCard {
    @ViewBuilder var revealStyleRow: some View {
        let gates = BarsGates(
            settings: model.config.settings,
            guiManaged: model.guiManaged
        )
        let reason = gates.inertReason(for: .kiwishelf(.revealStyle))
        // Four styles outgrow the label column's row in German, so
        // the strip sits under its label, as the speed strip does
        // (#4152 ▸ 2b, #3254).
        SettingsRowShape(alwaysStacks: true) {
            SettingsRowLabel(label: Self.revealLabel, help: Self.revealHelp)
        } control: {
            Self.revealStrip(selection: shelf.revealStyle)
        }
        .modifier(GreyOut(active: reason != nil || animationsOff))
        .searchAnchored(SettingsCatalog.bars.kiwishelfRevealStyle)
        if reason == nil, gates.growPlaysAsUnfold {
            note(BarsGateHelp.growPlaysAsUnfold)
        }
        SettingsDisclosure(
            SettingsCatalog.bars.kiwishelfDurations,
            isExpanded: $durationsExpanded,
            scrollHoisted: true,
            summary: durationsSummary
        ) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(BarsRowOrder.kiwishelfDurations, id: \.id) {
                    durationRow($0)
                }
            }
            .padding(.top, 8)
        }
        // One sentence for the picker and the reveal's own length,
        // which grey together; the expand plays regardless.
        if let reason {
            caption(reason)
        }
        // Under the picker and the drawer, which grey together
        // under Off (#3471).
        if animationsOff { animationsOffNote }
    }

    /// The shut drawer says Off while its rows play nothing
    /// (#3471); otherwise it carries no summary.
    private var durationsSummary: String? {
        animationsOff
            ? L("kiwishelf.durations.summary.off", "Off") : nil
    }

    /// KiwiDesk's own Off (#3238), which greys the Reveal picker
    /// and both Durations rows, the stored values kept (#3471).
    private var animationsOff: Bool { model.appWide.animationReduceMotion }

    /// Why the picker and the Durations rows grey, outside the
    /// grey, pointing at the speed preset that owns the fix (#3471).
    private var animationsOffNote: some View {
        let speed = SettingsCatalog.colors.animationSpeed
        return CrossReferenceRow(
            prose: BarsGateHelp.animationsOffProse,
            linkTitle: L(
                "kiwishelf.durations.animations_off.link",
                "%1$@ ▸ %2$@",
                SettingsDestination.looks.title,
                speed.text
            ),
            destination: .looks,
            row: speed
        )
        .font(.caption)
    }

    /// Whether no bar hides, so the reveal's switch takes no input.
    private var revealInert: Bool {
        BarsGates(
            settings: model.config.settings,
            guiManaged: model.guiManaged
        ).inertReason(for: .colours(.animationsOnReveal)) != nil
    }

    /// A reason sentence under what it greys, outside the grey.
    func caption(_ reason: BarsGates.InertReason) -> some View {
        note(BarsGateHelp.sentence(for: reason))
    }

    /// A caption-weight line under a row.
    func note(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(SettingsTheme.ink3)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The reveal's and the expand's switches (owner rulings
    /// 2026-10-21 and 2026-11-12, #3236), in the Durations drawer:
    /// the reveal's greys with the picker, and both grey under
    /// KiwiDesk's Off (#3471). Both lengths are Lua-only.
    @ViewBuilder func durationRow(_ key: SettingKey) -> some View {
        let animations = $model.config.settings.animations
        let children = SettingsCatalog.bars.kiwishelfDurations.children
        switch key {
        case .colours(.animationsOnReveal):
            ToggleRow(
                label: children.onReveal.text,
                isOn: animations.onReveal,
                help: L(
                    "kiwishelf.on_reveal.help",
                    "Off, a hidden bar appears and leaves at once."
                )
            )
            .modifier(GreyOut(active: revealInert || animationsOff))
            .searchAnchored(
                SettingsCatalog.bars.kiwishelfDurations.children
                    .onReveal
            )
        case .colours(.animationsOnExpand):
            ToggleRow(
                label: children.onExpand.text,
                isOn: animations.onExpand,
                help: L(
                    "kiwishelf.on_expand.help",
                    "Off, the bars land in place at once when you "
                        + "switch Spaces."
                )
            )
            .modifier(GreyOut(active: animationsOff))
            .searchAnchored(
                SettingsCatalog.bars.kiwishelfDurations.children
                    .onExpand
            )
        default:
            let _ = assertionFailure("not a Durations row: \(key.id)")
            EmptyView()
        }
    }

    /// The strip at its natural width, each style its own label's.
    static func revealStrip(
        selection: Binding<KiwiShelf.RevealStyle>
    ) -> some View {
        SegmentedPicker(
            spokenLabel: revealLabel,
            reservesWeight: true,
            selection: selection,
            options: AppBarOptions.revealStyle.map { ($0.1, $0.0) }
        )
        .fixedSize()
    }

    static var revealLabel: String {
        L("kiwishelf.reveal_style.label", "Reveal")
    }

    static var revealHelp: String {
        L(
            "kiwishelf.reveal_style.label.help",
            "How a hidden bar appears: \u{201C}%1$@\u{201D} brings "
                + "the whole bar in from the screen edge; "
                + "\u{201C}%2$@\u{201D} grows it out of its mark, "
                + "and unfolds on a \u{201C}%5$@\u{201D} "
                + "background; \u{201C}%3$@\u{201D} "
                + "stretches it out of the mark along the edge, "
                + "then deepens it, or springs each box out of the "
                + "mark; \u{201C}%4$@\u{201D} fades it in where it "
                + "stands. A bar with no mark grows or unfolds "
                + "from the middle of the screen edge.",
            L("kiwishelf.reveal_style.slide", "Slide"),
            L("kiwishelf.reveal_style.grow", "Grow"),
            L("kiwishelf.reveal_style.unfold", "Unfold"),
            L("kiwishelf.reveal_style.fade", "Fade"),
            L("app_bar.background_style.boxed", "Boxed")
        )
    }
}
