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
        case .fitBorderOff:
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
        case .borderOff, .fitBorderOff:
            NeedsCaption.on(L("border.title", "Focus border"))
        case .glowOff:
            NeedsCaption.on(L("border.glow", "Glow effect"))
        }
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
