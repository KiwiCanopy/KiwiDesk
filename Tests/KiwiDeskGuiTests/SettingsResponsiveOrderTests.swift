import Foundation
import Testing

@testable import KiwiDesk

/// The responsive pass's ORDER (#678 turn 17a): the preview
/// goes first, then the row layout, then the chrome — and
/// controls never. Since #4152 the bands are cut on the PAGE
/// column, the window less its sidebar or rail.
///
/// The suite exists because that order is the whole design and
/// nothing else can see it. Each band's own properties read
/// fine in isolation; what goes wrong is one of them moving to
/// a different threshold, so that a window sheds its chrome
/// while the preview still has a column, or the rows reflow
/// while the pill still floats over them. So the assertions
/// walk every supported width rather than sampling the
/// breakpoints, and state the order as implications between
/// the properties rather than as a table of expected values —
/// a table would be a second copy of the enum.
@Suite("Responsive order")
struct SettingsResponsiveOrderTests {
    private static let root = SourceScan.repoRoot(
        from: #filePath
    )

    /// Every page-column width a window can actually leave,
    /// narrowest first. Read off the windows from the hard
    /// minimum up rather than assumed: below the rail breakpoint
    /// the rail leaves a WIDER column than the sidebar does just
    /// above it, so window width and column width are not one
    /// ladder.
    private var supportedWidths: [CGFloat] {
        Set(
            stride(
                from: SettingsWidthClass.minimum,
                through: 1600,
                by: 1
            ).map { SettingsWidthClass.column(window: $0) }
        ).sorted()
    }

    private func bandAt(_ column: CGFloat) -> SettingsWidthClass {
        SettingsWidthClass.of(column: column)
    }

    /// The three numbers, restated on purpose — the one place
    /// in this suite that does. They are a RULING (digest turn
    /// 17a), not a value derived from anything the tree owns,
    /// so there is nothing to derive them from and this is the
    /// only record that they are what was ruled. What it buys
    /// is that a retune has to edit a test that says so, rather
    /// than passing as an implementation detail; every other
    /// assertion here derives from the enum instead.
    @Test("the bands are the digest's three breakpoints")
    func bandsAreTheBreakpoints() {
        // Beside the 200 pt sidebar set 8 pt in, a window sheds at
        // the width it did beside none (#4152 ▸ Ruling 6).
        let side = SettingsWidthClass.sidebarSpan
        #expect(side == 216)
        #expect(SettingsWidthClass.railSpan == 92)
        #expect(SettingsWidthClass.panelBreakpoint == 1200 - side)
        #expect(SettingsWidthClass.rowBreakpoint == 900 - side)
        #expect(SettingsWidthClass.chromeBreakpoint == 820 - side)
        #expect(SettingsWidthClass.minimum == 720)
        #expect(SettingsWidthClass.railBreakpoint == 760)
        // Inclusive at the top of each band, so a window sized
        // exactly to a breakpoint keeps the fuller form.
        let at = { (window: CGFloat) in
            bandAt(SettingsWidthClass.column(window: window))
        }
        #expect(at(1200) == .wide)
        #expect(at(1199) == .medium)
        #expect(at(900) == .medium)
        #expect(at(899) == .compact)
        #expect(at(820) == .compact)
        #expect(at(819) == .tight)
        #expect(at(760) == .tight)
        // The rail hands a narrow window its column back.
        #expect(at(759) == .compact)
        #expect(at(720) == .compact)
    }

    /// The order, as implications. Read the failure message as
    /// "this width sheds things in the wrong sequence".
    @Test("nothing is shed out of order, at any width")
    func theOrderHolds() {
        for width in supportedWidths {
            let band = bandAt(width)
            // A docked preview means nothing after it has gone
            // yet: the preview is FIRST.
            if band.docksPanel {
                #expect(!band.stacksRows)
                #expect(!band.collapsesChrome)
            }
            // Collapsed chrome is LAST, so everything before it
            // has already gone.
            if band.collapsesChrome {
                #expect(band.stacksRows)
                #expect(!band.docksPanel)
            }
            // One threshold, not two spellings of 900.
            #expect(band.docksSavePill == band.stacksRows)
        }
    }

    /// Each step gets a band of its own — the ladder is three
    /// separate widths, not two steps landing together.
    ///
    /// `theOrderHolds` cannot see this and that is not a gap in
    /// it: implications forbid chrome collapsing BEFORE rows
    /// reflow, and say nothing about the two happening at the
    /// same width. Collapsing the header at 900 satisfies every
    /// one of them (guard-prover, 2026-08-11), and it would
    /// silently retire the compact band — an arrangement the
    /// digest drew a frame for.
    @Test("each step has a band of its own")
    func stepsDoNotMerge() {
        let bands = supportedWidths.map(bandAt)
        // Shed the preview, and nothing else yet.
        #expect(
            bands.contains {
                !$0.docksPanel && !$0.stacksRows
            }
        )
        // Shed the row axis, and still keep the chrome.
        #expect(
            bands.contains {
                $0.stacksRows && !$0.collapsesChrome
            }
        )
        // And shed the chrome.
        #expect(bands.contains { $0.collapsesChrome })
        // The fullest form is reachable too, or the ladder has
        // no top.
        #expect(bands.contains { $0.docksPanel })
    }

    /// A window with no saved frame opens with the sidebar and
    /// rows that keep their label column: never two-line rows and
    /// a docked save bar for someone who asked for nothing (code
    /// review + architecture review, 2026-08-11; #4152).
    @Test("a first launch keeps the sidebar and the row layout")
    @MainActor
    func firstLaunchKeepsRows() {
        let width = SettingsWindowController.firstRunWidth
        #expect(!SettingsWidthClass.drawsRail(window: width))
        let column = SettingsWidthClass.column(window: width)
        #expect(!bandAt(column).stacksRows)
        #expect(width >= SettingsWidthClass.minimum)
    }

    /// Widening never takes something away. The nesting is
    /// what makes the order a ladder rather than four
    /// independent verdicts — a band that dropped the preview
    /// but kept a wider band's row axis would satisfy every
    /// implication above and still be incoherent.
    @Test("each band is a superset of the narrower one")
    func bandsNest() {
        for (narrow, wide) in zip(
            supportedWidths,
            supportedWidths.dropFirst()
        ) {
            let here = bandAt(narrow)
            let wider = bandAt(wide)
            #expect(!(here.docksPanel && !wider.docksPanel))
            #expect(!(wider.stacksRows && !here.stacksRows))
            #expect(
                !(wider.collapsesChrome && !here.collapsesChrome)
            )
        }
    }

    /// "Controls never", in the one form a test can hold: an
    /// area that HAS a preview always has exactly one way to
    /// it, whatever the width and whatever the user answered.
    /// A fourth state — no card and no offer — is the failure
    /// this totality forbids, and it is one deleted `else`
    /// away in a view.
    @Test("an offered preview always has exactly one form")
    func previewIsAlwaysReachable() {
        for width in supportedWidths {
            let band = bandAt(width)
            for answer in [true, false] {
                let form = SettingsPreviewForm.at(
                    band,
                    shown: answer
                )
                #expect(SettingsPreviewForm.allCases.count == 3)
                // Docked is the wide band's, and it ignores the
                // answer — there is no close affordance on a
                // docked panel to produce one.
                #expect((form == .docked) == band.docksPanel)
                // The user's answer, where there is one, is
                // stated in its own terms rather than by
                // re-running the implementation's expression:
                // a test written from the code under it agrees
                // with that code's bugs.
                if !band.docksPanel, answer == true {
                    #expect(form == .floating)
                }
                if !band.docksPanel, answer == false {
                    #expect(form == .offer)
                }
            }
        }
    }

    /// Below the docking width no band opens the card unasked:
    /// a card covering the rows on every navigation is what the
    /// user came to edit hidden (#1854).
    @Test("no undocked band opens the card unasked")
    func noBandOpensTheCard() {
        #expect(
            SettingsPreviewForm.at(.medium, shown: false) == .offer
        )
        #expect(
            SettingsPreviewForm.at(.compact, shown: false) == .offer
        )
        #expect(
            SettingsPreviewForm.at(.tight, shown: false) == .offer
        )
        // The shell starts every mount at `false`
        // (`DetailPanelTests`); opening it is the user's alone.
        #expect(
            SettingsPreviewForm.at(.tight, shown: true)
                == .floating
        )
    }

    /// The shell spends BOTH floors through the constants the
    /// bands are cut from — a second literal in the frame is how
    /// the window comes to resize below its own narrowest band.
    ///
    /// The HEIGHT half was a literal `540`, and this needle pinned
    /// it as one, until #859 wanted the same number to bound a
    /// sheet and found nothing to derive from: its own bounds went
    /// in as literals with a comment claiming a relation to this
    /// frame that did not hold (code review, 2026-08-17). Naming
    /// the pair is what makes that relation assertable, so the
    /// needle now demands the constant rather than the number.
    @Test("the shell's minimums are the bands' minimums")
    func shellSpendsTheMinimum() throws {
        let source = try squashed(
            "Sources/KiwiDesk/Settings/SettingsView.swift"
        )
        #expect(
            source.contains(
                ".frame(minWidth:SettingsWidthClass.minimum,"
                    + "minHeight:SettingsWidthClass.minimumHeight)"
            )
        )
    }

    private func squashed(_ path: String) throws -> String {
        let url = Self.root.appendingPathComponent(path)
        let raw = try String(contentsOf: url, encoding: .utf8)
        #expect(!raw.isEmpty)
        return SourceScan.stripComments(raw)
            .split(whereSeparator: \.isWhitespace)
            .joined()
    }
}
