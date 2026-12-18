import Foundation
import Testing

@testable import KiwiDesk

/// One refusal cue (#1255): a blocked action DRAWS, and a drawn
/// pill may also sound.
///
/// The invariant that needs a guard is the placement, not the
/// sound: it is spoken from `soundIfDrawn`, which takes the
/// DRAWING's own verdict as its argument. A sound that can fire
/// without a pill re-creates the defect this replaced — a
/// refusal audible but invisible — and both primitives can
/// decline to draw: the size pill needs the private runtime, and
/// the sticky mark is gated on `sticky.mark`.
@Suite("Refusal cue seam", .tags(.census))
struct RefusalCueSeamTests {
    static let root = SourceScan.repoRoot(from: #filePath)

    static func stripped(_ text: String) -> String {
        SourceScan.stripComments(text)
            .split(whereSeparator: \.isWhitespace)
            .joined()
    }

    /// `url` through the family's strip cache, whitespace dropped
    /// (#1894: re-stripping both trees per test cost a CPU). A file
    /// of either scanned tree answers from `squeezed`, dropped once
    /// per run (#3712); any other file is dropped on each call.
    static func file(_ url: URL) throws -> String {
        if let text = try squeezed.get()[url.standardizedFileURL.path] {
            return text
        }
        return try squeeze(url)
    }

    static func squeeze(_ url: URL) throws -> String {
        try SourceScan.strippedSource(at: url)
            .split(whereSeparator: \.isWhitespace)
            .joined()
    }

    /// Every file under the Core and GUI trees, whitespace dropped,
    /// keyed by standardized path. A `static let`, so it is built
    /// once and every concurrent test waits on that one build.
    static let squeezed = Result { () throws -> [String: String] in
        var texts: [String: String] = [:]
        for target in ["KiwiDeskCore", "KiwiDesk"] {
            for file in try SourceScan.censusSources(
                under: root.appendingPathComponent("Sources/\(target)")
            ) {
                texts[file.standardizedFileURL.path] = try squeeze(file)
            }
        }
        return texts
    }

    static func core(_ file: String) throws -> String {
        try Self.file(
            root.appendingPathComponent(
                "Sources/KiwiDeskCore/\(file)"
            )
        )
    }

    static func tree(_ target: String) throws -> String {
        var joined = ""
        for file in try SourceScan.censusSources(
            under: root.appendingPathComponent("Sources/\(target)")
        ) {
            joined += try Self.file(file)
        }
        return joined
    }

    /// Every site that sounds hands in what the drawing returned,
    /// so the two cannot come apart at a call site.
    @Test("the sound is spoken only where a pill is drawn")
    func soundSitsWithTheDrawing() throws {
        let joined = try Self.tree("KiwiDeskCore")
        #expect(!joined.isEmpty)
        #expect(
            joined.contains(
                "funcsoundIfDrawn(_drew:Bool){ifdrew{soundRefusal()}}"
            ),
            Comment(
                rawValue: "the one gate between a drawing and a "
                    + "sound changed shape"
            )
        )
        // Derived rather than pinned (#1021): whatever the cue
        // sites number, EVERY one of them is a drawing call — so
        // the only `soundIfDrawn(` left over is its own
        // declaration.
        let drawn =
            joined.occurrences(
                of: "soundIfDrawn(flashSizeLimitPill("
            )
            + joined.occurrences(
                of: "soundIfDrawn(stickyMarks.flash("
            )
            // A bar shortcut's refusal (#761), through the door.
            + joined.occurrences(
                of: "soundIfDrawn(flashRefusalPill("
            )
            // A refusal with no focused window, on its screen
            // (#3526).
            + joined.occurrences(
                of: "soundIfDrawn(borders.flashScreenPill("
            )
        #expect(drawn > 0)
        #expect(joined.occurrences(of: "soundIfDrawn(") == drawn + 1)
        // And the speaker is reached only THROUGH that gate. The
        // count is read off the gate's own body rather than
        // restated (#1021, guard-prover 2026-09-05): a literal
        // here is retired by bumping it, which is exactly what a
        // second caller would do.
        let gate = try SourceScan.functionBody(
            of: "soundIfDrawn",
            in: "KiwiCore+SizeLimitPill.swift",
            under: "App"
        )
        let spoken = gate.occurrences(of: "soundRefusal()")
        #expect(spoken == 1)
        #expect(
            joined.occurrences(of: "soundRefusal()") == spoken + 1,
            Comment(
                rawValue: "a caller reached the speaker without "
                    + "passing a drawing's verdict (the +1 is "
                    + "its own declaration)"
            )
        )
    }

    /// The other direction, which the count above cannot see: a
    /// cue site that DRAWS and never offers the sound passes
    /// every clause there, since dropping the wrapper drops both
    /// sides of the derivation (guard-prover 2026-09-05).
    ///
    /// It matters because that is the direction the toggle's
    /// usefulness lives in — a refusal silently exempted from
    /// `refusal.sound` is a switch that does less than it says.
    @Test("every refusal's own drawing offers the sound")
    func everyDrawingIsOffered() throws {
        let pill = try Self.core("App/KiwiCore+SizeLimitPill.swift")
        let sticky = try Self.core("App/KiwiCore+StickyMarks.swift")
        // The one deliberate exemption, named by its own
        // spelling rather than counted: a paired refusal draws a
        // SECOND pill on the window that cannot move, and one
        // refusal sounds once. Since #1258 the pairing is the
        // renderer's (`ResizeRefusal.secondPill`), so the
        // exemption is one site rather than one per refusal.
        let anchorPill = "flashSizeLimitPill(second.window,"
        #expect(pill.occurrences(of: anchorPill) == 1)
        let unsounded =
            pill.occurrences(of: "flashSizeLimitPill(")
            - pill.occurrences(of: "funcflashSizeLimitPill(")
            - pill.occurrences(of: "borders.flashSizeLimitPill(")
            - pill.occurrences(
                of: "soundIfDrawn(flashSizeLimitPill("
            )
        #expect(
            unsounded == pill.occurrences(of: anchorPill),
            Comment(
                rawValue: "a size refusal draws without offering "
                    + "the sound — wrap it in soundIfDrawn, or "
                    + "name it beside the anchor pill"
            )
        )
        // The sticky family has no exemption at all.
        #expect(
            sticky.occurrences(of: "stickyMarks.flash(")
                == sticky.occurrences(
                    of: "soundIfDrawn(stickyMarks.flash("
                )
        )
    }

    /// The funnel may not reach the speaker except through a
    /// drawing's own verdict.
    ///
    /// Until #1258 this read "nothing may sound from a funnel at
    /// all", because the funnel sat one indirection ABOVE the
    /// drawing and neither primitive had decided whether it
    /// could draw. The redesign made the funnel the drawing site
    /// itself — one place where a refusal becomes a pill, a
    /// bump and a sound — so the shape to hold is no longer
    /// "silent" but "never ahead of the verdict": every sound in
    /// that body is `soundIfDrawn` over a drawing call, and the
    /// bare speaker appears nowhere in it.
    @Test("the funnel never sounds ahead of its drawing")
    func funnelSoundsOnlyOnAVerdict() throws {
        // Whitespace-stripped like every other needle here: the
        // funnel's call spans four lines.
        let body = Self.stripped(
            try SourceScan.functionBody(
                of: "cueResizeRefusal",
                in: "KiwiCore+SizeLimitPill.swift",
                under: "App"
            )
        )
        #expect(!body.isEmpty)
        #expect(
            !body.contains("soundRefusal()"),
            Comment(
                rawValue: "the funnel reached the speaker "
                    + "directly, ahead of any drawing's verdict"
            )
        )
        // Every offer it makes is over a drawing call, so the
        // verdict passed is the drawing's own.
        #expect(
            body.occurrences(of: "soundIfDrawn(")
                == body.occurrences(
                    of: "soundIfDrawn(flashSizeLimitPill("
                ),
            Comment(
                rawValue: "the funnel offered the sound on "
                    + "something other than a drawing's return"
            )
        )
        #expect(body.occurrences(of: "soundIfDrawn(") == 1)
        // And it still BUMPS. The rubber-band moved from five
        // call sites to one derived property, and deleting the
        // call here left the whole suite green — the derivation
        // has its own test, but nothing could see the funnel
        // stop reading it (guard-prover, 2026-09-05).
        #expect(
            body.contains("ifletdirection=refusal.bumpDirection{")
                && body.contains("flashDeadEnd("),
            Comment(
                rawValue: "the funnel stopped bouncing the ring "
                    + "on a refusal that reached a limit (#436)"
            )
        )
    }
}
