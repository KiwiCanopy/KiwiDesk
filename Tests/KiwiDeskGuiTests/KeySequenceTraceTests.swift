import Foundation
import Testing

@testable import KiwiDeskCore

/// The sequence trace is public in the unified log, so it says
/// what KiwiDesk decided and never which key was pressed (#3936).
@Suite("Key sequence trace (#3936)")
struct KeySequenceTraceTests {
    @Test("a line carries the outcome and the verdict alone")
    func lines() {
        #expect(
            KeyboardTap.trace(.unbound)
                == "key sequence: unbound -> swallow"
        )
        #expect(
            KeyboardTap.trace(.passed(closing: true))
                == "key sequence: passed(closing: true) -> pass"
        )
    }

    /// Every log call of the tap's event path is one of the two
    /// known ones; another, or one spelling its own text, could
    /// carry the key in scope there.
    @Test("the event path logs only the trace and the kept click")
    func eventPathLogs() throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDeskCore/Keys/"
                        + "KeyboardTap+Sequences.swift"
                )
        )
        let body = try #require(
            SourceScan.declarationBody(
                after: "func sequenceEvent(",
                in: source
            )
        )
        let logs = body.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.contains("sequenceLog") || $0.contains("onLog") }
        #expect(
            logs == [
                #"sequenceLog.log("\(Self.trace(decided), "#
                    + #"privacy: .public)")"#,
                #"sequenceLog.log("key sequence: click kept "#
                    + #"by a capture")"#,
            ]
        )
        #expect(
            source.contains(
                "static func trace(_ outcome: "
                    + "KeySequenceRouter.Outcome) -> String {"
            )
        )
    }
}
