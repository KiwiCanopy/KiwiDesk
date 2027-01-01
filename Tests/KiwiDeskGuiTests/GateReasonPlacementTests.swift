import Foundation
import Testing

@testable import KiwiDesk

/// The census answer to "does this greyed row owe its reason
/// inline?" (#815), checked against the rows that already draw
/// one.
///
/// That check is the whole point of deriving it rather than
/// listing it: a hand-kept register of which rows owe a sentence
/// is one more thing to forget, while a derivation that
/// reproduces every shipped instance on the day it lands is
/// checkable — and it answers for a row nobody has written yet.
///
/// Two earlier cuts of the derivation are recorded here because
/// each was wrong in a way the suite now pins. The first tested
/// the GATING row for `atRest` and so claimed the App Bar's
/// whole Show-more block owed inline sentences — two rows inside
/// one disclosure are adjacent when the reader sees them, which
/// is what `visibilityRank` compares. The second had no `remote`
/// channel and claimed every Colors & glass row owed one,
/// against `docs/ui-patterns.md`, which routes a gate on another
/// destination to a live `?` naming where to go.
@Suite("Gate reason placement (#815)")
@MainActor
struct GateReasonPlacementTests {
    private func channel(
        _ key: SettingKey
    ) -> GateReasonPlacement.Channel? {
        GateReasonPlacement.channel(key) { $0.placement }
    }

    /// Exactly these rows, no others. A new gated row joining
    /// the set is a real answer — draw its reason — and one
    /// leaving it means an adjacency changed, which is equally
    /// worth reading.
    ///
    /// Stated reach, since a green here is narrower than it
    /// looks: `channel` reads a row's OWN `gate:`, so a
    /// condition used only as a CONTAINER gate never reaches
    /// `causeIsOnSurface` at all — flipping `.reduceMotion`'s
    /// answer changes nothing here, proven by mutation
    /// (guard-prover, 2026-08-12). Promoting a container-only
    /// condition to a row gate therefore arrives carrying an
    /// answer nothing has ever checked; that promotion owes a
    /// case in this set.
    @Test("the derivation names the rows that owe a sentence")
    func owedRowsAreTheKnownSet() {
        let owed = SettingKey.allCases.filter {
            GateReasonPlacement.owesInlineReason($0) {
                $0.placement
            }
        }
        #expect(
            Set(owed) == [
                // Shipped inline before #815, and the reason the
                // derivation is checkable at all.
                .general(.startAtLogin),
                // Its neighbour (#1542): greyed by Sparkle's own
                // refusal, a cause shown nowhere else, so
                // `AutoInstallRow` draws the sentence under it.
                .general(.installUpdatesAutomatically),
                // #1741: the two app-wide rows grey under a
                // Lua-owned config, a cause shown nowhere on
                // General, so each draws its sentence.
                .general(.refusalSound),
                .general(.quitGridTargetDepth),
                // #2144: the layout plate's switch, the same shape.
                .shortcuts(.modeCue),
                // #2142: the Desktop switch cue, the same shape.
                .shortcuts(.desktopCue),
                .shortcuts(.hyperKey),  // #1870, on its own card
                .shortcuts(.shortcutBase),
                .shortcuts(.modifierSides),  // #2601, the same card
                .shortcuts(.kiwiHubSides),  // #4166
                // #4460, #4167: off by a row of the Sides card.
                .desktopOverview(.spaceIcons),
                .desktopOverview(.layoutSymbols), .clipboard(.removeAfter),
                .clipboard(.historyLimit), .clipboard(.skipLargerThan),
                .clipboard(.recordRemoteCopies), .clipboard(.clear),
                // #4528: greyed by a Lua-owned config alone.
                .spaceOverview(.screens), .spaceOverview(.showNames),
                // #3089: the Tiling off hide rows, greyed by the
                // focus border switch and the bars' Show values,
                // both on other pages, so each links there.
                .behaviour(.tilingOffHidesBorders),
                .behaviour(.tilingOffHidesBars),
                .spaces(.lineups),  // #3821
                // #3346: greyed by the bars' and the Pocket's Show.
                .kiwishelf(.maximizedVisibility),
                // #2524, #2971: the Space switch pickers, the same
                // shape on Colors ▸ Animations, one sentence for both.
                .colours(.spaceTransition),
                .colours(.spaceScrollTransition),
                // #3238: the speed preset, the same shape.
                .colours(.animationSpeed),
                // The Reveal row beside it greys while no bar hides:
                // the bars' values sit above it, not that a reveal
                // needs a hiding bar (owner ruling, 2026-10-21).
                .kiwishelf(.revealStyle),
                .colours(.animationsOnReveal), .kiwishelf(.handleThickness),
                // Back in the set with #1392: the stored-profile
                // arm (cause on the surface) retired, and the
                // one that greys now — a stored Save with no
                // sidecar to file into — is visible nowhere on
                // this page.
                .profiles(.profileBindings),
                // The same shape since #1360: Fit layout gaps reads
                // the focus border switch on another card.
                .borders(.borderFitGaps),
                .borders(.borderFitGapsExtraSpacing),
                // #1775: a Space's own gaps grey while it floats,
                // which the Space list picks, not the overrides box.
                .gaps(.perSpaceOverride),
                // #2422: its own minimum size greys on Monocle,
                // picked in the Space list too.
                .behaviour(.minSizePerSpaceOverride),
                // #1685: Copy Setup Prompt greys on a translocated
                // copy, a cause shown nowhere else; Add to Claude
                // Desktop shares that one sentence (#2258).
                .ai(.addToClaudeDesktop), .ai(.copySetupPrompt),
                // #2103: KiwiVision's app-wide rows grey under a
                // Lua-owned config, a cause shown nowhere on its
                // page, so each draws its sentence.
                .kiwiVision(.dim), .kiwiVision(.blur), .kiwiVision(.maximize),
                .kiwiVision(.fadeCurve), .kiwiVision(.appearance),
                .kiwiVision(.clearWallpaper),
                .kiwiVision(.clearApp), .kiwiVision(.neverDimmed),
                // A lens's page draws it under its draft cards.
                .kiwiVision(.lenses),
                // #3074, #3369: Restore at the defaults, Long swipes
                // with no pan swipe; each row's caption says why.
                .shortcuts(.restoreDefaults), .shortcuts(.scrollLongSwipes),
            ]
        )
    }

    /// A card an OS accessibility switch greys whole draws its
    /// reason in a warning box too, beside the `?` (owner ruling,
    /// 2026-10-21): the Animations card draws the box under its
    /// own switch, with the one fix.
    @Test("an OS switch that greys a whole card warns in a box")
    func osSwitchWarnsInABox() throws {
        let card = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Looks/MotionCard.swift"
            )
        let source = SourceScan.stripComments(
            try String(contentsOf: card, encoding: .utf8)
        )
        .split(whereSeparator: \.isWhitespace).joined()
        #expect(
            source.contains(
                "ifreduceMotion{Self.reduceMotionBox}"
            )
        )
        #expect(
            source.contains(
                "WarningBox(text:reduceMotionWarning,accessoryBelow:true)"
                    + "{Button(openAccessibilityTitle)"
                    + "{openAccessibilityDisplay()}"
            )
        )
    }

    /// The other two channels, pinned by one member each — a
    /// derivation that collapsed to "everything is inline" would
    /// satisfy the test above only by also emptying these.
    @Test("adjacency and remoteness are still distinguished")
    func theOtherChannelsHoldMembers() {
        // Both inside the KiwiShelf card: the reader opens one
        // thing and sees the cause beside the effect.
        #expect(
            channel(.kiwishelf(.backgroundFit)) == .adjacent
        )
        // Colors & glass: its bar-colour rows are gated by
        // switches that live on the Bars destination, which is
        // the case `ColorsAndGlassHelp`'s anchors answer.
        #expect(
            channel(.kiwishelf(.borderColor)) == .remote
        )
        // A row with no gate has no channel at all.
        #expect(channel(.spaceBar(.spaceBarVisibility)) == nil)
    }

    /// `SpacesGateHelp.remote` agrees with the census.
    ///
    /// The set is a second, hand-kept copy of an answer
    /// `GateReasonPlacement.channel` already derives — keyed on
    /// the REASON where the census is keyed on the `SettingKey`
    /// — so nothing stopped the two drifting: a gate retargeted
    /// to an on-page owner would leave the anchor drawing, and a
    /// new `.remote` row would get none (architect review,
    /// 2026-08-16). `InertReason.isRemote` now derives the set.
    @Test("the remote reason set agrees with the census")
    func remoteMatchesTheCensus() {
        // Every key the census calls `.remote` on this surface
        // resolves to a reason the set contains…
        let remoteKeys: [SettingKey] = [
            .layout(.gridOverrideColumns),
            .layout(.gridOverrideRows),
            .layout(.trackOverrideLimit),
        ]
        for key in remoteKeys {
            #expect(channel(key) == .remote)
        }
        // …and the set is pinned whole: a reason joins only when
        // its owners all sit on another destination.
        #expect(
            SpacesGateHelp.remote
                == [.autoSizedGrid, .autoTracks, .monocleMaximizes]
        )
        // The co-located sibling stays OUT, by the census's own
        // answer rather than by assertion: its owner renders as
        // the row directly above it.
        #expect(
            channel(.layout(.gridOverrideFillEmptyCells))
                != .remote
        )
        #expect(
            !SpacesGateHelp.remote.contains(.rigidGrid)
        )
    }

    /// The per-space overrides' remote anchor, now that it
    /// exists (#841, closed 2026-08-16).
    ///
    /// This test used to RECORD the gap — the three rows were
    /// classified `.remote` and drew no anchor at all, so their
    /// reason reached `.help()` only and a keyboard or VoiceOver
    /// user got "dimmed" and nothing else. It was written to
    /// fail the day an anchor landed, which is what asked for
    /// this rewrite.
    ///
    /// It now asserts the anchor rather than its absence, and
    /// asserts the two halves the rule actually requires: the
    /// sentence NAMES A DESTINATION, and it is a live link
    /// rather than a `Text`, or the pointer is dead
    /// (`docs/ui-patterns.md`).
    ///
    /// Stated limit: these needles see the CALL, not the
    /// sentence behind it — a `crossReference(for:)` returning
    /// nil leaves every needle satisfied and nothing drawn
    /// (guard-prover, 2026-08-16). That state is caught by
    /// `CrossReferenceRowSlotTests.theRemoteGateProsePlacesItsLink`,
    /// which requires a sentence for every reason in
    /// `SpacesGateHelp.remote`. The pair is the net; neither
    /// half is.
    @Test("the per-space remote gates carry a live anchor")
    func perSpaceOverridesCarryTheirAnchor() throws {
        for key: SettingKey in [
            .layout(.gridOverrideColumns),
            .layout(.gridOverrideRows),
            .layout(.trackOverrideLimit),
        ] {
            #expect(
                channel(key) == .remote,
                Comment(
                    rawValue:
                        "\(key.id) changed channel — if its "
                        + "gating control now has a row on the "
                        + "per-space surface, it no longer needs "
                        + "the remote anchor below"
                )
            )
        }
        let path = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/"
                    + "SpaceOverrides/SpaceOverrideRows"
                    + "+ModeRows.swift"
            )
        let source = SourceScan.stripComments(
            try String(contentsOf: path, encoding: .utf8)
        )
        .filter { !$0.isWhitespace }
        // A LIVE pointer, not hover text.
        #expect(
            source.contains("CrossReferenceRow("),
            Comment(
                rawValue:
                    "the remote rows lost their anchor — a dim "
                    + "with only `.help()` is the dead end #841 "
                    + "closed"
            )
        )
        // Both gated classes reach it, not just whichever one
        // was fixed first.
        for key in [
            "gridOverrideColumns", "trackOverrideLimit",
        ] {
            #expect(
                source.contains(
                    "remoteGateReference(for:.layout(.\(key))"
                ),
                Comment(
                    rawValue: "\(key) draws no remote anchor"
                )
            )
        }
    }

    /// The second found row (#1360): the Fit action draws its
    /// reason as a sibling AFTER its dimmed controls, off the
    /// derivation, and keeps its title's `?` outside the dim.
    @Test("the Fit action draws its reason outside the dim")
    func theFitActionDrawsItsReason() throws {
        let path = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/"
                    + "GapsAndBorders/FitGapsAction.swift"
            )
        let source = SourceScan.stripComments(
            try String(contentsOf: path, encoding: .utf8)
        )
        .split(whereSeparator: \.isWhitespace)
        .joined()
        let title = try #require(source.range(of: "title"))
        let dim = try #require(
            source.range(of: "GreyOut(active:inertReason!=nil")
        )
        // The dim's RECEIVER is `controls`, adjacent to the
        // title: a stack wrapping both under one GreyOut keeps
        // the title textually first and dims it all the same
        // (#1360, guard-prover).
        #expect(
            source.contains(
                "titlecontrols.modifier(GreyOut(active:inertReason!=nil"
            )
        )
        let sentence = try #require(
            source.range(
                of: "ifletinertReason,owesInlineReason{NeedsCaption("
                    + "text:GapsBordersGateHelp.needs(for:inertReason)"
            )
        )
        #expect(title.upperBound < dim.lowerBound)
        #expect(
            dim.upperBound < sentence.lowerBound,
            "the reason must be a sibling of the dimmed controls"
        )
        #expect(
            source.contains(
                "GateReasonPlacement.owesInlineReason("
                    + ".borders(.borderFitGaps))"
            )
        )
    }
}
