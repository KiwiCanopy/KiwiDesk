import KiwiDeskCore

/// Help explanations for disabled Gaps & Borders controls: a
/// sentence is authored once, HERE, never beside a row —
/// `GapsAndBordersGateWiringTests` reds on a second copy (#678).
@MainActor
enum GapsBordersGateHelp {
    static func sentence(
        for reason: GapsBordersGates.InertReason
    ) -> String {
        switch reason {
        case .borderOff:
            return L(
                "border.controls.disabled",
                "Turn on %1$@ to edit these settings.",
                L("border.title", "Focus border")
            )
        case .gapBorderOff:
            return L(
                "border.fit_gaps.disabled",
                "Turn on %1$@ to fit the gaps to it.",
                L("border.title", "Focus border")
            )
        case .glowOff:
            return L(
                "border.glow_size.disabled",
                "Turn on %1$@ to adjust its size.",
                L("border.glow", "Glow effect")
            )
        }
    }

    /// What a row greyed for `reason` waits on, in the caption
    /// under it (#4152 ▸ lane 8).
    static func needs(for reason: GapsBordersGates.InertReason) -> String {
        switch reason {
        case .borderOff, .gapBorderOff:
            NeedsCaption.on(L("border.title", "Focus border"))
        case .glowOff:
            NeedsCaption.on(L("border.glow", "Glow effect"))
        }
    }

    /// The choice's own name, in the card's help and where a changed
    /// gap says its value.
    static var borderWidth: String {
        L("gaps.border_width", "Focus border width")
    }

    /// The Gaps card's `?`: what the choice leaves room for (#4608).
    static var followingGaps: String {
        L(
            "gaps.border_width.help",
            "“%1$@” leaves just enough room for the border and its "
                + "glow. Inner gaps leave room for two borders when "
                + "unfocused windows show one too.",
            L("gaps.border_width", "Focus border width")
        )
    }

    /// Why a gap that follows the border is 0 pt.
    static var gapsWithoutBorder: String {
        L(
            "gaps.border_width.off",
            "0 pt while %1$@ is off.",
            L("border.title", "Focus border")
        )
    }

    /// The gap masters' acknowledgement (#1383): the slider stays
    /// live over a "mixed" readout and the first drag converges
    /// every edge, the way an inspector treats a mixed selection.
    static var edgesDiffer: String {
        L(
            "gaps.master.differ.help",
            "The edges are set differently right now; "
                + "a value here sets all of them."
        )
    }
}
