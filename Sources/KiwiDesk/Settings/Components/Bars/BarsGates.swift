import KiwiDeskCore

/// Resolves Bars area gating states to structured reason codes (#520, #678,
/// `GapsBordersGates`, `GeneralGates`, `LayoutDefaultsGates`,
/// `BarsGateHelp.sentence`). The census is the one copy of container
/// exemptions.
struct BarsGates {
    let settings: TilingSettings
    /// Whether the GUI owns the config — the app-wide rows' gate.
    var guiManaged = true

    /// Why a bar block or shown-bar-gated row is inert.
    enum InertReason: Hashable {
        /// Boxed draws a box per item — no plate to size.
        case boxedShelf
        /// The bars sit on different edges, so nothing shares one
        /// (#1731).
        case barsSplit
        /// The shelf's font family is not installed, so System
        /// draws and the family has no weights to offer (#1681).
        case fontMissing(family: String)
        /// Every bar reads Always, so nothing reveals (owner
        /// ruling, 2026-10-21).
        case noBarHides
        /// Nothing rests as a handle, so its thickness sizes nothing
        /// (#3451).
        case noHandle
    }

    /// Runtime-gated keys this resolver answers directly. Data, so
    /// the guard asserts the split against the census — a new
    /// runtime-gated bars row landing in neither set reds. A bars
    /// row's `.setting` gate is wiring's, as gui.md rules.
    static let resolved: Set<SettingKey> = [
        .kiwishelf(.revealStyle),
        .colours(.animationsOnReveal),
        .kiwishelf(.handleThickness),
    ]

    /// Runtime-gated bars keys answered elsewhere.
    static let resolvedElsewhere: Set<SettingKey> = []

    /// Resolves a row's declared runtime gate (#2228).
    func inertReason(for key: SettingKey) -> InertReason? {
        switch key {
        case .kiwishelf(.revealStyle):
            // Core's setter verdict (#3066 ruling 4).
            let effect = SettingEffectCoverage.effect(of: key, in: settings)
            return effect?.reason == .noBarHides ? .noBarHides : nil
        case .colours(.animationsOnReveal):
            return settings.someBarHides ? nil : .noBarHides
        case .kiwishelf(.handleThickness):
            return settings.someHandleRests ? nil : .noHandle
        default:
            assertionFailure("BarsGates does not own \(key.id)")
            return nil
        }
    }

    // MARK: - Shelf row predicates (wiring)

    /// Why order and share are inert: the two bars sit on
    /// different edges, so nothing shares one (#1731). A hidden
    /// bar's shortcut still lays it beside the other, so order and
    /// share stay live whatever the visibilities (#761).
    var bothBarsReason: InertReason? {
        // Split only where no screen fuses them (#1948).
        let fused = settings.screenVariants.contains {
            $0.sharedBarEdge != nil
        }
        return fused ? nil : .barsSplit
    }

    /// True when the shelf draws a box per item, so no plate is
    /// there for the background size to fit.
    var boxedShelf: Bool {
        settings.kiwishelf.backgroundStyle == .boxed
    }

    /// True when Core plays the Grow pick as Unfold (#2556): the
    /// setter verdict's `no_plate` (#3066 ruling 4).
    var growPlaysAsUnfold: Bool {
        SettingEffectCoverage.effect(
            of: .kiwishelf(.revealStyle),
            in: settings
        )?.reason == .noPlate
    }

    /// Why the font weight is inert: the family is not installed.
    @MainActor var fontWeightReason: InertReason? {
        let family = settings.kiwishelf.fontFamily
        return BarFont.isInstalled(family)
            ? nil : .fontMissing(family: family)
    }
}

/// Explanatory hover/help text for bar gate reasons (#678).
@MainActor
enum BarsGateHelp {
    /// The Position master's acknowledgement while the bars or the
    /// Pocket sit on different edges (#1731, #3376) — not an
    /// `InertReason`: the master stays live, and a pick re-fuses
    /// them.
    static var edgesDiffer: String {
        L(
            "kiwishelf.edge.differ.help",
            "The bars and the Pocket, or their screens, sit on "
                + "different edges right now; choosing here puts "
                + "them all on one edge on every screen."
        )
    }

    /// A master's `?`, and the caption under it, while only another
    /// screen count's stored values differ (#3644, #4152 ▸ lane 6).
    static var otherSetupDiffers: String {
        L(
            "kiwishelf.master.other_setup",
            "Another screen setup has values of its own. Choosing "
                + "here clears them."
        )
    }

    /// The Show master's acknowledgement while the bars and the
    /// Pocket show differently (#761, #2978): the master stays live,
    /// and a pick sets them all.
    static var visibilityDiffers: String {
        L(
            "kiwishelf.show.differ.help",
            "Your bars and the Pocket show differently right now; "
                + "choosing here sets them all."
        )
    }

    /// The Position master's `?` while a screen or area puts a bar
    /// or the Pocket on an edge of its own (`screenEdgesDiffer`,
    /// #3612): it names the picker.
    static var edgesDifferPerScreen: String {
        L(
            "kiwishelf.edge.differ_per_screen.help",
            "Some screens or areas put a bar or the Pocket on its own "
                + "edge — pick one under \u{201C}%1$@\u{201D} in "
                + "\u{201C}%2$@\u{201D} to see it. Choosing here puts "
                + "every bar and the Pocket on one edge on every "
                + "screen.",
            L("kiwishelf.scope.label", "Screen or area"),
            L("kiwishelf.show.each_bar", "Each bar and Pocket")
        )
    }

    /// The Show master's `?` while a screen or area shows a bar its
    /// own way (#3517 ruling 32), pointing at the picker (#3612).
    static var visibilityDiffersPerScreen: String {
        L(
            "kiwishelf.show.differ_per_screen.help",
            "Some screens or areas show a bar their own way — pick one "
                + "under \u{201C}%1$@\u{201D} in \u{201C}%2$@\u{201D} "
                + "to see it. Choosing here sets every bar and the "
                + "Pocket on every screen.",
            L("kiwishelf.scope.label", "Screen or area"),
            L("kiwishelf.show.each_bar", "Each bar and Pocket")
        )
    }

    /// A bar's own Show row's `?` while a screen or area shows that
    /// bar its own way (#3517 ruling 32).
    static var screenShowsDiffer: String {
        L(
            "kiwishelf.show.screens_differ.help",
            "Some screens or areas show this bar their own way — pick "
                + "one under \u{201C}%1$@\u{201D} above to see it. "
                + "Picking here sets it on every screen.",
            L("kiwishelf.scope.label", "Screen or area")
        )
    }

    /// The Reveal row's note while Grow plays as Unfold on a
    /// Boxed shelf (#2556) — not an `InertReason`: nothing greys.
    static var growPlaysAsUnfold: String {
        L(
            "kiwishelf.reveal_style.grow_boxed",
            "On a \u{201C}%1$@\u{201D} background, \u{201C}%2$@"
                + "\u{201D} plays as \u{201C}%3$@\u{201D}.",
            L("app_bar.background_style.boxed", "Boxed"),
            L("kiwishelf.reveal_style.grow", "Grow"),
            L("kiwishelf.reveal_style.unfold", "Unfold")
        )
    }

    /// Why the Durations rows grey under KiwiDesk's Off (#3471),
    /// with `CrossReferenceRow.linkSlot` where the speed link goes:
    /// the remote pointer their census `.setting` owner on Looks &
    /// Animations asks for, the grey itself a wiring predicate.
    static var animationsOffProse: String {
        L(
            "kiwishelf.durations.animations_off",
            "Animations are off in every profile. Pick a speed in %1$@.",
            CrossReferenceRow.linkSlot
        )
    }

    /// A bar row's `?` while its screens or areas differ (#1948),
    /// pointing at the picker (#3612).
    static var screensDiffer: String {
        L(
            "kiwishelf.edge.screens_differ.help",
            "Your screens or areas put this bar on different edges — "
                + "pick one under \u{201C}%1$@\u{201D} above to see "
                + "it. Picking an edge here puts it there on every "
                + "screen.",
            L("kiwishelf.scope.label", "Screen or area")
        )
    }

    /// The Pocket row's `?` while its screens differ (#3376).
    static var pocketScreensDiffer: String {
        L(
            "kiwishelf.edge.pocket.screens_differ.help",
            "Your screens or areas put the Pocket on different edges "
                + "— pick one under \u{201C}%1$@\u{201D} above to see "
                + "it. Picking an edge here puts it there on every "
                + "screen.",
            L("kiwishelf.scope.label", "Screen or area")
        )
    }

    /// What a row greyed for `reason` waits on, in a caption beside
    /// it (#4152 ▸ lane 6); nil where the row already says it.
    static func needs(for reason: BarsGates.InertReason) -> String? {
        switch reason {
        case .boxedShelf:
            return L(
                "kiwishelf.background_fit.needs_plain",
                "Needs %1$@: %2$@",
                L("kiwishelf.background_style.label", "Background style"),
                L("app_bar.background_style.plain", "Plain")
            )
        case .barsSplit:
            return L(
                "kiwishelf.bars_split.needs",
                "Needs both bars on one edge"
            )
        // The font row above warns; the reveal and the handle carry
        // their sentence as a note.
        case .fontMissing, .noBarHides, .noHandle:
            return nil
        }
    }

    static func sentence(for reason: BarsGates.InertReason) -> String {
        switch reason {
        case .boxedShelf:
            return L(
                "kiwishelf.background_fit.boxed_only",
                "\u{201C}%1$@\u{201D} draws a box per item, "
                    + "not a shared plate, so there is "
                    + "nothing to size.",
                L("app_bar.background_style.boxed", "Boxed")
            )
        case .barsSplit:
            return L(
                "kiwishelf.bars_split.help",
                "Applies while both bars share an edge."
            )
        case .fontMissing(let family):
            return L(
                "kiwishelf.font_weight.missing_family",
                "“%1$@” isn't installed, so there is no weight "
                    + "of its own to choose.",
                family
            )
        case .noBarHides:
            return L(
                "kiwishelf.reveal_style.no_bar_hides",
                "No bar ever hides, so there is nothing to reveal."
            )
        case .noHandle:
            return L(
                "kiwishelf.handle_thickness.no_handle",
                "Nothing rests as a handle on any screen, so there is "
                    + "nothing to size."
            )
        }
    }
}
