import Foundation
import Testing

/// Every refused resize is CLASSIFIED (#1258): each `.fail` a
/// resize path can return either cues the user or is named here
/// as one only a machine reads.
///
/// Scope, stated because the suite's name over-promises: it
/// reads `.fail`-SHAPED refusals. A path that refuses by
/// returning `.ok()` after a write nothing renders is invisible
/// here — which is exactly the shape of the fifth site #1258
/// found, so this register is one net rather than the net.
///
/// A hand-listed set of arms is what let that site survive the
/// change that went looking for it — #1258 shipped
/// with four wirings and a census in an issue comment, and the
/// empty-stack-zone case was found by review afterwards, drawing
/// "Minimum window size reached" on a window filling the screen.
/// So the register is derived from source: a `.fail` added to a
/// resize path reds this until its author says which it is.
@Suite("Resize refusal census (#1258)")
struct ResizeRefusalCensusTests {
    /// The directory every resize verb refuses from. DERIVED
    /// rather than hand-listed: a register whose roots are typed
    /// out is a register a new file joins silently, which is the
    /// failure this suite exists to close one level down
    /// (gui.md's root-coverage convention).
    static let directory = "Sources/KiwiDeskCore/Commands"

    /// A file is in scope when it names a resize verb — every
    /// `KiwiCore+Resize*` and the track's own writer file, plus
    /// the shared writers, which refuse too.
    ///
    /// What it trades: this is a FILENAME predicate, so a
    /// `Commands/` file that refuses a resize under some other
    /// name escapes it silently. That is a weaker claim than
    /// "derived", and the honest one — scoping by content would
    /// have to decide what a resize refusal looks like, which is
    /// the question the register itself exists to answer.
    static func inScope(_ name: String) -> Bool {
        name.hasSuffix(".swift")
            && (name.contains("Resize") || name.contains("Ratio"))
    }

    /// Every refusal a resize path returns, by the FIRST literal
    /// of its message, and what the user gets. `nil` means the
    /// press is deliberately wordless, and the value says why —
    /// which is the whole register: a wordless refusal that no
    /// one argued for is the defect this suite exists to catch.
    ///
    /// The keys are message fragments rather than line numbers
    /// so a moved guard does not red, and a REWORDED one does:
    /// the wording is what the reason below is about.
    static let classified: [String: String] = [
        // Cued — the user sees a pill.
        "resize not supported in ":
            "layoutHasNoResize — monocle (#1255); the floating "
            + "layout left the set with #1184 and grid with #763",
        "the grid is a single pile":
            "ownMaximum on a grow, gridNoOtherTrack on a shrink — "
            + "equal cells under the floor cascade the Space, so "
            + "no track divides (#763, #2707)",
        "the cell spans the grid on this axis":
            "ownMaximum on a grow, gridNoOtherTrack on a shrink — "
            + "the cell reaches both outer edges on the axis "
            + "(#763, #2707)",
        "this zone does not divide \\(spans)":
            "noAxisHere — the other axis divides (#1255)",
        "focused window is alone in its column":
            "nothingToDivide — the column has one member (#1258)",
        "only one track":
            "nothingToDivide — the track set has one member (#1258)",
        "the focused window fills its track along ":
            "nothingToDivide — the track has one member (#1258)",
        "the track is at its app's maximum":
            "ownMaximum — every member of the track stops at a "
            + "learned ceiling and the track draws it (#1488)",
        "the run shows one window a page":
            "nothingToDivide — a BSP learned run shows one window "
            + "a page, so nothing along it divides (#3794)",
        "the focused window is alone in its run":
            "nothingToDivide — a scrolled run shows one window, so "
            + "no share moves; the caller says whether the other "
            + "axis divides (#2235)",
        "every shown window is at its minimum":
            "ownMinimum on a shrink, neighborMinimum on a grow — "
            + "every shown window of the run sits at its floor "
            + "(#2235)",
        "the window's share is at its limit":
            "ownMinimum on a tap's shrink, whose weight is at its floor "
            + "above the window's; a held step ends with no cue (#2709)",
        "the focused window is fullscreen":
            "windowIsFullscreen — it fills a macOS Space of its "
            + "own (#670), refused ONCE in resize() ahead of every "
            + "path (#1298); the window has a frame to draw on",
        // Wordless, deliberately: no window to draw on, or a
        // caller that is not a person.
        "expected a boolean":
            "argument parse — a CLI/IPC contract, never a gesture",
        "expected axis (x|y) and delta":
            "argument parse — a CLI/IPC contract, never a gesture",
        "no active space":
            "nothing on screen to draw a pill on",
        "no focused window":
            "a floating space whose members all resize "
            + "themselves (#1184) reached the mode switch, so "
            + "there was no focus at all: nothing to draw a pill "
            + "on. This arm's silence is its own — the sibling "
            + "default: arm DOES cue",
        "no focused tiled window":
            "no focus at all — nothing to draw on. No live focus "
            + "takes no part in this layout: a native-fullscreen "
            + "one is kept out by resize()'s guard on the "
            + "keyboard side and the drag pipeline's slot gate "
            + "on the mouse side (#1298, "
            + "FullscreenResizeTiledTests), and an active home "
            + "never drops its own sticky (#1301, "
            + "ActiveHomeStickyMembershipTests) — a construction "
            + "net",
        "unknown window":
            "the id is gone; nothing to draw on",
        "no screen to lay the space out on":
            "the clamp folds on the render's partition (#1488), "
            + "which needs a screen; `screen(for:in:)` falls "
            + "back to the main one, so this is no screen at "
            + "all — nothing to draw on",
        "track has no local window":
            "every member is a visiting traveler; #414's rule",
        "a tiled sticky window can be resized only ":
            "a traveler's share write is refused (#308); the "
            + "sticky mark carries this one, not the pill",
    ]

    private func source(_ path: String) throws -> String {
        let root = SourceScan.repoRoot(from: #filePath)
        let text = try SourceScan.strippedSource(
            at: root.appendingPathComponent(path)
        )
        // Fail shut: an unreadable file would pass every needle.
        try #require(!text.isEmpty, "\(path) read empty")
        return text
    }

    /// The first string literal of each `.fail(` in a file, and
    /// what it could not read.
    ///
    /// The literal must open IMMEDIATELY after the paren: a
    /// `.fail(reason)` taking a variable would otherwise harvest
    /// the next literal anywhere downstream and file an
    /// unrelated sentence under a classified key — measured
    /// green on a probe (guard-prover). Those are counted as
    /// `opaque` instead, and one is a red: the register cannot
    /// classify what it cannot read.
    private func refusals(
        in text: String
    ) -> (literals: [String], opaque: Int) {
        var found: [String] = []
        var opaque = 0
        var rest = Substring(text)
        while let hit = rest.range(of: ".fail(") {
            rest = rest[hit.upperBound...]
            let head = rest.drop(while: { $0 == " " || $0 == "\n" })
            guard head.first == "\"" else {
                opaque += 1
                continue
            }
            let after = head.index(after: head.startIndex)
            guard let close = head[after...].firstIndex(of: "\"")
            else { break }
            found.append(String(head[after..<close]))
            rest = head[close...]
        }
        return (found, opaque)
    }

    @Test("Every resize refusal is cued or argued")
    func everyRefusalIsClassified() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(Self.directory)
        let names = try FileManager.default
            .contentsOfDirectory(atPath: root.path)
            .filter(Self.inScope)
            .sorted()
        // Fail shut on the walk itself.
        #expect(names.count >= 6, "resize files not found")
        var seen: Set<String> = []
        for name in names {
            let text = try source(
                "\(Self.directory)/\(name)"
            )
            let read = refusals(in: text)
            #expect(
                read.opaque == 0,
                """
                \(name) refuses with a message this register \
                cannot read — it must be a literal, or the \
                register silently files someone else's sentence.
                """
            )
            for message in read.literals {
                seen.insert(message)
                #expect(
                    Self.classified[message] != nil,
                    """
                    \(name) refuses with "\(message)" and this \
                    register does not say what the user gets. \
                    Cue it, or add it with the reason it stays \
                    wordless (#1258).
                    """
                )
            }
        }
        // The register may not outlive its call sites either: a
        // stale entry is a claim about code that is gone.
        for message in Self.classified.keys {
            #expect(
                seen.contains(message),
                """
                The register names "\(message)", which no resize \
                path returns any more — drop the entry.
                """
            )
        }
        // Belt to the two loops above, which already force equal
        // cardinality between them — it has never redded alone
        // and cannot (guard-prover, 2026-09-06). The actual
        // non-vacuity nets are the `names.count` floor and the
        // empty-read `#require`; this comment used to claim that
        // job for this line.
        #expect(seen.count == Self.classified.count)
    }
}
