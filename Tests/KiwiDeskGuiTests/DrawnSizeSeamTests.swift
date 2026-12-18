import Foundation
import Testing

/// **Adoption's draw wait asks the one drawn-size test and no AX**
/// (#3828). `track` holds back a layer-0 window announced at no
/// drawable size through `awaitsDraw`, which reads
/// `FloatDetection.drawsVisibly` (#2840), so the float raise, the
/// empty-switch yield and adoption cannot disagree on what "no
/// size" is; the poll reads SkyLight alone. The create arm reaches
/// `track` with live AX no fixture can drive, so the call site is
/// pinned here; `ArrivalAdoptionTests` holds the behaviour.
@Suite("Drawn size seam (#3828)", .tags(.census))
struct DrawnSizeSeamTests {
    private static var core: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
    }

    private static func body(
        of declaration: String,
        in path: String
    ) throws -> String {
        let text = try SourceScan.strippedSource(
            at: core.appendingPathComponent(path)
        )
        return String(
            try #require(
                SourceScan.declarationBody(after: declaration, in: text),
                "\(declaration) is gone"
            )
        )
    }

    @Test("track asks awaitsDraw before it judges the window")
    func trackAsksTheWait() throws {
        let track = try Self.body(
            of: "func track(",
            in: "Events/EventLoop+Tracking.swift"
        )
        let wait = try #require(track.range(of: "!awaitsDraw("))
        let layer = try #require(
            track.range(of: "let layer = level ?? server.layer")
        )
        let facts = try #require(track.range(of: "WindowFacts.read("))
        #expect(layer.lowerBound < wait.lowerBound)
        #expect(wait.lowerBound < facts.lowerBound)
        let awaits = try Self.body(
            of: "func awaitsDraw(",
            in: "Events/EventLoop+DrawWait.swift"
        )
        #expect(awaits.contains("FloatDetection.drawsVisibly("))
        #expect(awaits.contains("drawWait.onArm()"))
    }

    /// The poll costs the main actor no AX message, and judges
    /// "drawn" as `track` does: through `drawnBounds` and
    /// `drawsVisibly`, never a bounds read or size test of its own.
    @Test("the poll judges as track does and reads no AX")
    func pollReadsNoAX() throws {
        let file = "Events/EventLoop+DrawWait.swift"
        let poll = try Self.body(of: "func pollDrawWaits(", in: file)
        for needle in ["AXHelper", "AXUIElement", "track(", "readBounds("] {
            #expect(!poll.contains(needle), "poll names \(needle)")
        }
        #expect(poll.contains("reconcileOffMain("))
        let awaits = try Self.body(of: "func awaitsDraw(", in: file)
        for body in [poll, awaits] {
            #expect(body.contains("drawnBounds("))
            #expect(body.contains("FloatDetection.drawsVisibly("))
        }
        let bounds = try Self.body(of: "func drawnBounds(", in: file)
        #expect(
            bounds.filter { !$0.isWhitespace }
                .contains("server.bounds??drawWait.readBounds(")
        )
    }

    /// The table's arm reaches the core's poll, once.
    @Test("bootstrap wires the draw wait's arm once")
    func armIsWiredOnce() throws {
        let boot = try SourceScan.strippedSource(
            at: Self.core.appendingPathComponent(
                "App/KiwiCore+Bootstrap.swift"
            )
        )
        let wires = boot.filter { !$0.isWhitespace }
            .components(separatedBy: "drawWait.onArm=")
        #expect(wires.count == 2, "\(wires.count - 1) wirings")
        #expect(
            boot.filter { !$0.isWhitespace }
                .contains(
                    "drawWait.onArm={[weakself]inself?.scheduleDrawWait()}"
                )
        )
        // The cap follows the core's injected timings.
        #expect(
            boot.filter { !$0.isWhitespace }
                .contains("drawWait.cap=timings.transientRetrackDelay")
        )
    }

    /// Under `AX/` and `Events/`, a side compared with 1 is spelled
    /// in `drawsVisibly` alone, either way round. Trade: whitespace
    /// is stripped and the needle reads only a literal `1` or
    /// `1.0`, so a named constant or an `isEmpty` test of the rect
    /// passes unseen.
    @Test("the size test is spelled once in the adoption trees")
    func sizeTestIsSpelledOnce() throws {
        let needle = try Regex(
            #"(width|height)(<=|<|>=|>)1(\.0+)?(?![0-9.])"#
                + #"|(^|[^0-9.])1(\.0+)?(<=|<|>=|>)[\w.]*(width|height)"#
        )
        var hits: [String: Int] = [:]
        var scanned = 0
        for dir in ["AX", "Events"] {
            let root = Self.core.appendingPathComponent(dir)
            for file in try SourceScan.censusSources(under: root) {
                let text = try SourceScan.strippedSource(at: file)
                    .filter { !$0.isWhitespace }
                scanned += text.isEmpty ? 0 : 1
                let count = text.matches(of: needle).count
                if count > 0 { hits[file.lastPathComponent] = count }
            }
        }
        #expect(scanned > 50, "\(scanned) files scanned")
        // `drawsVisibly`'s width and height.
        #expect(hits == ["FloatDetection.swift": 2])
    }
}
