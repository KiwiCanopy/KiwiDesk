import Foundation
import Testing

/// The GUI half of the overview's ⌃↩ (#3761), which no behavior
/// suite reaches: `KiwiHubFollowChordTests` injects the key-window
/// reading and fires the hook by hand, so each wiring below could
/// go with every suite green. Pinned by needle, each in the body
/// that owns it, comments stripped.
///
/// Limits, failing OPEN: a needle matches its spelling, so a call
/// moved behind a helper of another name reds here though it still
/// runs; and the delivery clause reads that the event reaches the
/// panel's door, never which flags it carries beyond `.control`.
@Suite("KiwiHub's follow chord is wired (#3761)", .tags(.census))
struct KiwiHubFollowWiringTests {
    private func source(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(path)
        )
    }

    /// The balanced `open`…`close` run after `opener`'s first match.
    private func body(
        after opener: String,
        in text: String,
        open: Character = "{",
        close: Character = "}"
    ) throws -> String {
        let range = try #require(text.range(of: opener))
        let chars = Array(text)
        var cursor = text.distance(
            from: text.startIndex,
            to: range.upperBound
        )
        return try #require(
            SourceScan.balanced(
                chars,
                from: &cursor,
                open: open,
                close: close
            )
        )
    }

    /// How often `needle` occurs across the GUI tree, comments
    /// stripped: a second writer of a once-wired hook reds here.
    private func writers(of needle: String) throws -> Int {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        return try SourceScan.censusSources(under: root).reduce(0) {
            $0
                + (try SourceScan.strippedSource(at: $1))
                .components(separatedBy: needle).count - 1
        }
    }

    @Test("each hook has one writer in the GUI tree")
    func oneWriterEach() throws {
        #expect(try writers(of: "onKiwiHubFollow =") == 1)
        #expect(try writers(of: "onKiwiHubBack =") == 1)
        #expect(try writers(of: "model.onScopeChange =") == 1)
    }

    @Test("the key window reports its side, read only for KiwiHub")
    func sideIsReported() throws {
        let gui = try source(
            "Sources/KiwiDesk/Jump/JumpPanelController+TapChords.swift"
        )
        let conformance = try body(
            after: "extension JumpPanel: KiwiHubSideReporting",
            in: gui
        )
        #expect(conformance.contains("scope()"))
        #expect(conformance.contains("scope() == .windows ? back() : nil"))
        let reading = try source(
            "Sources/KiwiDeskCore/Events/EventLoop+RaiseStandDown.swift"
        )
        let read = try body(
            after: "ownKeyWindowReading() -> OwnKeyWindowReading?",
            in: reading
        )
        let gate = try body(after: "if reading.isKiwiHub", in: read)
        #expect(gate.contains("as? KiwiHubSideReporting"))
        #expect(gate.contains("hub?.kiwiHubBack"))
    }

    @Test("a side switch re-reads the hold")
    func sideSwitchReReads() throws {
        let controller = try source(
            "Sources/KiwiDesk/Jump/JumpPanelController+Wiring.swift"
        )
        let closure = try body(
            after: "model.onScopeChange =",
            in: controller
        )
        #expect(closure.contains("core.kiwiHubSideDidChange()"))
    }

    @Test("the tap's fire reaches the panel's own door")
    func fireReachesThePanel() throws {
        let app = try source("Sources/KiwiDesk/AppDelegate+KiwiHub.swift")
        let hook = try body(
            after: "core.keys.onKiwiHubFollow =",
            in: app
        )
        #expect(hook.contains("deliverFollowChord()"))
        let back = try body(after: "core.keys.onKiwiHubBack =", in: app)
        #expect(back.contains("deliverBackChord(repeated: $0)"))
        let gui = try source(
            "Sources/KiwiDesk/Jump/JumpPanelController+TapChords.swift"
        )
        let deliver = try body(
            after: "func deliverFollowChord()",
            in: gui
        )
        #expect(deliver.contains("modifiers: .control"))
        let step = try body(
            after: "func deliverBackChord(repeated: Bool)",
            in: gui
        )
        #expect(step.contains("panel?.back()"))
        #expect(step.contains("repeated: repeated, on: .windows"))
        let send = try body(after: "on scope: JumpScope\n    )", in: gui)
        #expect(send.contains("panel.sendEvent(event)"))
        #expect(send.contains("isARepeat: repeated"))
    }
}
