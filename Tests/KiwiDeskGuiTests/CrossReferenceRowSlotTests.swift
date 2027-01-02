import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A `CrossReferenceRow` renders the destination's name AT the position
/// its prose puts it, which only works while the prose carries
/// `CrossReferenceRow.linkSlot`. Without one the link falls to the end of
/// the sentence — the row's old fixed-order `HStack` shape — and the key
/// has to be authored dangling ("… — edit them in"), which is what forced
/// `ja`, `ko`, `zh-Hans`, `zh-Hant` and `ru` to end their translations on
/// a colon or a bare preposition. That fallback is deliberate (a missed
/// call site still renders a followable pointer rather than losing
/// navigation) and therefore silent.
///
/// **The prose is ASSERTED, not scanned for.** The first cut of
/// this suite resolved each call site's `prose:` expression to
/// its declaration and asked whether that source mentioned the
/// slot. guard-prover shipped two mutations straight past it:
/// `overrideProse` and `appBarState` both branch, and one
/// `contains` over a whole body is satisfied by whichever arm
/// still carries a slot — so the singular-space sentence and the
/// monocle sentence could each go back to dangling under a green
/// suite. That is the shipped defect reproducing, and it is the
/// same failure `LayoutSchematicCountTests` was red-proofed
/// against: a substring a scan can find while the branch beside
/// it answers nothing (gui-census-rows.md, the live-preview clause). The
/// producers are `internal` and `static` for that reason, and
/// every branch is driven below.
///
/// The scan that remains does only what asserting values cannot:
/// notice a call site whose prose is not in the asserted set —
/// a NEW cross-reference. `everyRowIsAsserted` is the coupling,
/// and it reds on the fourth row rather than covering it.
///
/// **These assertions do not read English, and cannot say which
/// locale they DO read.** `L()` resolves through the shipped
/// catalogs, and the locale is not merely the runner's: several
/// GUI suites call `LocalizationManager.shared.select(…)`
/// concurrently, some without restoring. What these strings are
/// in is whatever a concurrent suite last set. Coverage survives
/// that — every catalog carries the specifier, so the slot lands
/// whichever one answers — but do not read a green run as a
/// statement about the English.
///
/// The English is held by another tool, and that coupling is
/// what makes the gap safe rather than merely unnoticed: a call
/// site whose ENGLISH literal loses its specifier while a
/// translation keeps one fails the specifier-drift contract in
/// `scripts/localization_guards.py` ("adds %1$@ relative to the
/// English"), which `extract-keys --check` runs inside
/// `scripts/lint.sh` — so pre-commit, the verify gate and CI all
/// refuse it. Verified by mutation 2026-08-03: reverting a row
/// to its shipped dangling English redded lint on every shipped
/// locale at exit 1 while this suite stayed green.
///
/// Pinning a locale here instead was rejected for the reason
/// above — `LocalizationManager.shared` is global state that
/// concurrent suites already fight over, and `.serialized`
/// orders tests only within one suite.
///
/// Out of scope by the same authority: a CATALOG value that drops
/// its `%N$@` restores the dangling render for that one locale.
/// `@MainActor` because the prose producers are, being members of
/// SwiftUI views and of a type beside them.
@MainActor
@Suite("Cross-reference link position", .tags(.census))
struct CrossReferenceRowSlotTests {
    private static var slot: String { CrossReferenceRow.linkSlot }

    /// Every rendered cross-reference, as `file:expression` with
    /// ALL whitespace stripped.
    ///
    /// Hand-listed on the ONE side that has to be: this is the set
    /// the value assertions below cover, so a row added without a
    /// matching assertion reds. The other side is derived from source.
    ///
    /// Keyed by FILE, not by expression alone. Two of these
    /// are `Self.`-scoped, which names a different type in every
    /// file — so on expression alone a second view declaring an
    /// identically-named producer without a slot matched an
    /// entry already present and was covered by nothing
    /// (guard-prover, first cut).
    ///
    /// Whitespace is stripped, not collapsed: collapsing leaves a space
    /// where a line break was, so `swift format` re-wrapping a call — a
    /// rename past 79 chars forces one — redded a guard nothing broke.
    ///
    /// One entry names a BINDING rather than a producer, and the
    /// file+expression key does not close the hole there: `LayoutCard`'s row
    /// binds an optional sentence, so the scan sees `appBarProse`
    /// and re-pointing that binding at a different producer would leave this
    /// comparison identical while `theAppBarProsePlacesItsLink` went on
    /// asserting an orphaned `LayoutCardText.appBarState`. Named: the
    /// others carry their producer; only this row can't.
    private static let asserted: Set<String> = [
        "MotionCard.swift:Self.scrollingXrefProse",
        "MotionCard.swift:Self.barsXrefProse",
        "LayoutCard.swift:LayoutCardText.ownValues(own)",
        "LayoutCard+Track.swift:prose",  // LayoutDefaultsPageTests
        "LayoutCard.swift:appBarProse",
        "SpaceOverrideRows+ModeRows.swift:prose",
        "RoleColorCards.swift:ColorsAndGlassHelp.focusedItemReference",
        "RoleColorCards.swift:ColorsAndGlassHelp.dimmedReference",
        "WindowMarksColorCard.swift:ColorsAndGlassHelp.unfocusedReference",
        "WindowMarksColorCard.swift:ColorsAndGlassHelp.dimmedReference",
        // Siblings assert these; ShelfBorderColorGateTests the border.
        "GesturesShelfEntries.swift:prose",  // MouseTrackpadPageTests
        "MacHabitRow.swift:prose",  // MacChecklistCrossReferenceTests
        "AppRulesSection+Lists.swift:Self.noSpacesProse",  // AppRulePinTests
        "BarColorCards.swift:ColorsAndGlassHelp.shelfBorderReference",
        "KiwiShelfCard.swift:Self.lookReference",  // LookReferenceTests
        "GapsEditor.swift:Self.lookReference",  // LookReferenceTests
        "StickyMarkEditor.swift:Self.shortcutsProse",
        "SharedLookPointer.swift:follows?Self.sharedProse:Self.ownProse",
        "SpacesSection+LiveOnly.swift:Self.noProfileProse",
        "SpacesSection.swift:Self.shortcutsProse",
        "LineupsCard.swift:Self.shortcutsProse",  // LineupsCardTests
        "LineupsCard+Add.swift:LineupsGateHelp.sentence(for:.oneArea)",
        "AILookPointer.swift:Self.prose",
        "KiwiShelfKeyRows.swift:Self.caption(key)",  // #761
        "TilingOffRows.swift:link.prose",  // TilingOffRowsTests
        "OverrideGapsRow.swift:Self.borderProse",  // OverrideGapsRowTests
        "KiwiVisionMaximizeSummary.swift:prose",  // #3161
        // KiwiVisionCensusRenderTests ▸ pointerPlacesItsLink.
        "KiwiVisionSection.swift:Self.prose(chord:chord)",
        "KiwiHubSidesCard.swift:KiwiHubSideWords.foot",
        "KiwiHubSidesCard.swift:KiwiHubSideWords.offLink",  // `linksSit`
        "SpaceOverviewCard.swift:SpaceOverviewCardWords.foot",
        "SimpleLookCard.swift:Self.hintProse",  // SimpleSectionsTests
        "SimpleSpacesCard.swift:Self.hintProse",  // SimpleSectionsTests
        "MaximizeCard.swift:prose",  // MaximizeCaptionSlotTests (#3062)
        "MaximizeShareCaption.swift:Self.prose(axis:axis)",
        "ShelfShowRow.swift:Self.monocleMaximizesProse",  // #2976
        "BarMasterNote.swift:prose",  // FollowStatusTests
        "PocketCard.swift:Self.edgeProse(edgeWords)",  // and the next two
        "PocketCard.swift:Self.colorProse",
        "PocketCard.swift:Self.keysProse",
        "LayoutCard+Rows.swift:LayoutHelp.monocleMaximizeBarsProse",
        "MaximizeCard.swift:LayoutDefaultsGateHelp.sentence(for:reason)",
        "KiwiShelfCard+Reveal.swift:BarsGateHelp.animationsOffProse",
        "SpaceBarCard+RowHelpers.swift:Self.lineupProse",  // BarsNeedsTests
    ]

    // MARK: - The values

    @Test func theShortcutsProsesPlaceTheirLink() {
        #expect(SpacesSection.shortcutsProse.contains(Self.slot))
        #expect(StickyMarkEditor.shortcutsProse.contains(Self.slot))
    }

    /// The Looks page's pointer to the AI page (#1685).
    @Test func theAILookProsePlacesItsLink() {
        #expect(AILookPointer.prose.contains(Self.slot))
    }

    @Test func theMotionCardProsePlacesItsLink() {
        #expect(MotionCard.scrollingXrefProse.contains(Self.slot))
        #expect(MotionCard.barsXrefProse.contains(Self.slot))
    }

    /// The focused-item row's link under the Second accent
    /// group (#1310) — one branch, one value.
    @Test func theFocusedItemProsePlacesItsLink() {
        #expect(
            ColorsAndGlassHelp.focusedItemReference.contains(Self.slot)
        )
    }

    /// The unfocused row's link under the Window marks grid
    /// (#1310) — one branch, one value.
    @Test func theUnfocusedProsePlacesItsLink() {
        #expect(
            ColorsAndGlassHelp.unfocusedReference.contains(Self.slot)
        )
    }

    /// The Colors & glass groups' link for their dimmed rows
    /// (#1857), one value at both mounts.
    @Test func theDimmedProsePlacesItsLink() {
        #expect(
            ColorsAndGlassHelp.dimmedReference.contains(Self.slot)
        )
    }

    /// Both arms. The singular one renders whenever exactly one
    /// space overrides — the common case — and was the arm
    /// guard-prover gutted with the suite still green.
    ///
    /// `overriding` is an unbounded `Int` and the `1`/not-`1`
    /// split is today's implementation, not the type's: a third
    /// arm keyed on, say, `>= 10` is invisible both to a sampled
    /// domain and to `everyRowIsAsserted`, whose call-site
    /// expression would not change. The range below is wide
    /// enough to cross any threshold worth writing; an arm above
    /// it owes a case here in the same change set.
    @Test(arguments: 0...12)
    func theOwnValuesProsePlacesItsLink(_ overriding: Int) {
        #expect(
            LayoutCardText.ownValues(overriding).contains(Self.slot)
        )
    }

    /// Every layout that hosts an App Bar, in both bar states.
    /// The modes come from `appBarHost(for:)` — Core's one copy
    /// of who may show a bar, and the same authority the switch
    /// in `appBarState` is exhaustive over — so a third hosting
    /// layout arrives here without this list being edited, and
    /// reds as a nil rather than killing the process the way the
    /// `assertionFailure` this replaced did.
    @Test func theAppBarProsePlacesItsLink() throws {
        let settings = TilingSettings()
        let hosting = LayoutMode.allCases.filter {
            settings.appBarHost(for: $0) != nil
        }
        #expect(!hosting.isEmpty)
        for mode in hosting {
            for on in [true, false] {
                let prose = try #require(
                    LayoutCardText.appBarState(mode, on: on),
                    "\(mode) hosts a bar with no sentence"
                )
                #expect(
                    prose.contains(Self.slot),
                    "\(mode) on=\(on) never places its link"
                )
            }
        }
    }

    /// The per-space editor's remote-gate pointers (#841).
    ///
    /// Driven off `SpacesGateHelp.remote` rather than a list of
    /// two, so a third remote reason is covered by existing —
    /// and the two halves are asserted together on purpose: a
    /// reason in `remote` with no sentence draws no pointer at
    /// all, which is the state #841 was filed about, and a
    /// sentence without the slot puts the link at the end where
    /// no translation can move it.
    @Test func theRemoteGateProsePlacesItsLink() throws {
        #expect(!SpacesGateHelp.remote.isEmpty)
        for reason in SpacesGateHelp.remote {
            let prose = try #require(
                SpacesGateHelp.crossReference(for: reason),
                "\(reason) is remote with no pointer sentence"
            )
            #expect(
                prose.contains(Self.slot),
                "\(reason) never places its link"
            )
        }
        // A reason has prose exactly when it is remote: an inline
        // pointer sends the reader away from the switch beside
        // them, and prose outside `remote` sends gapsRow down a
        // branch that draws no reason at all (#3123).
        for reason in SpacesGates.InertReason.allCases {
            #expect(
                (SpacesGateHelp.crossReference(for: reason) != nil)
                    == SpacesGateHelp.remote.contains(reason),
                "\(reason): prose and channel disagree"
            )
        }
    }

    /// Every rendered row's prose is one the assertions above
    /// cover. A fourth cross-reference reds here — which is the
    /// point, since nothing else would notice it was authored
    /// without a slot.
    @Test func everyRowIsAsserted() throws {
        let found = try Self.proseExpressions()
        // A scan that finds no call site (a missing root throws, a
        // moved file does not) would match nothing on either side.
        #expect(!found.isEmpty, "no CrossReferenceRow call sites")
        #expect(found == Self.asserted)
    }

    // MARK: - Scanning

    private static func proseExpressions() throws -> Set<String> {
        let tree = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources")
            .appendingPathComponent("KiwiDesk")
        var out: Set<String> = []
        for file in try SourceScan.censusSources(under: tree) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            for call in calls("CrossReferenceRow(", in: source) {
                if let prose = argument("prose", in: call) {
                    out.insert(
                        "\(file.lastPathComponent):\(prose)"
                    )
                }
            }
        }
        return out
    }

    /// Each application's balanced argument list.
    private static func calls(
        _ needle: String,
        in source: String
    ) -> [String] {
        let text = Array(source)
        let wanted = Array(needle)
        var out: [String] = []
        var i = 0
        while i + wanted.count <= text.count {
            guard text[i..<(i + wanted.count)].elementsEqual(wanted)
            else {
                i += 1
                continue
            }
            var cursor = i + wanted.count - 1
            guard
                let arguments = SourceScan.balanced(
                    text,
                    from: &cursor,
                    open: "(",
                    close: ")"
                )
            else {
                i += wanted.count
                continue
            }
            out.append(arguments)
            i = cursor
        }
        return out
    }

    /// The argument labelled `label`, with ALL whitespace
    /// stripped so that reformatting the call cannot move it.
    private static func argument(
        _ label: String,
        in arguments: String
    ) -> String? {
        let parts = SourceScan.topLevelArguments(of: arguments)
        let prefix = "\(label):"
        return
            parts
            .map {
                $0.split(whereSeparator: \.isWhitespace)
                    .joined()
            }
            .first { $0.hasPrefix(prefix) }
            .map { String($0.dropFirst(prefix.count)) }
    }
}
