import Foundation
import Testing

/// The desktop yield's wirings no behaviour suite sees go missing,
/// since the live hand-over runs in no test (#3861, #3848).
@Suite("Desktop yield wiring (#3861)", .tags(.census))
struct DesktopYieldSeamTests {
    private static let home = "KiwiCore+DesktopYield.swift"

    /// A caller of the seam itself leaves Finder's report followed.
    @Test("One door calls the focus seam")
    func seamHasOneCaller() throws {
        #expect(try files(spelling: "desktopYield.focus?(") == [Self.home: 1])
    }

    /// Without the landing a pick of Finder is dropped for the whole
    /// second, and macOS never reports it again.
    @Test("The live hand-over tells what it sent and that it landed")
    func handOverTellsTheEcho() throws {
        let body = try SourceScan.functionBody(
            of: "desktopHandOverHooks",
            in: Self.home,
            under: "Commands"
        )
        #expect(body.contains("self?.stampDesktopYield(pid)"))
        #expect(body.contains("self?.desktopTookKey()"))
        #expect(body.contains("self?.desktopYieldUnsent()"))
        #expect(body.contains("raisedAhead(front, of: began"))
    }

    /// A ⌘Tab back to the app in front moves no state focus, so the
    /// hand-over must ask the report record too (#3857). The hooks'
    /// behaviour is `liveHandOverStopsAtTheReport`'s; this holds the
    /// live hand-over to them.
    @Test("The live hand-over stands down for a newer report")
    func handOverAsksTheReport() throws {
        let caller = try SourceScan.functionBody(
            of: "focusDesktop",
            in: Self.home,
            under: "Commands"
        )
        #expect(caller.contains("hooks: desktopHandOverHooks(app: pid)"))
        let hooks = try SourceScan.functionBody(
            of: "desktopHandOverHooks",
            in: Self.home,
            under: "Commands"
        )
        #expect(hooks.contains("let record = newerRecord"))
        #expect(
            hooks.contains(
                "desktopYieldStands(anchor: anchor, record: record)"
            )
        )
    }

    /// A hand-over unrecorded reads as the user's own ⌘Tab (#3847),
    /// so it is noted ahead of the front switch.
    @Test("A hand-over is noted as KiwiDesk's own activation")
    func handOverIsNoted() throws {
        let stamp = try SourceScan.functionBody(
            of: "stampDesktopYield",
            in: Self.home,
            under: "Commands"
        )
        #expect(stamp.contains("noteDesktopActivation(pid)"))
        let run = try SourceScan.functionBody(
            of: "handOver",
            in: "DesktopKeyHandOver.swift",
            under: "Commands"
        )
        let sent = try #require(run.range(of: "onSent()"))
        let go = try #require(run.range(of: "machine.bringForward()"))
        #expect(sent.lowerBound < go.lowerBound)
    }

    /// Without it ⌘Tab to Finder ends on the desktop for good.
    @Test("The live give-back is wired")
    func giveBackIsWired() throws {
        #expect(
            try files(spelling: "giveBack = desktopKeyReturn()") == [
                "KiwiCore+BootSeams.swift": 1
            ]
        )
    }

    private func files(spelling needle: String) throws -> [String: Int] {
        let core = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var found: [String: Int] = [:]
        for url in try SourceScan.censusSources(under: core) {
            let source = try SourceScan.strippedSource(at: url)
            let hits = source.components(separatedBy: needle).count - 1
            if hits > 0 { found[url.lastPathComponent] = hits }
        }
        return found
    }
}
