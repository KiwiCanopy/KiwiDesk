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
        // A row's ref and a scroll's direction each name the key.
        #expect(
            KeyboardTap.trace(.fired(ref: 7))
                == "key sequence: fired -> swallow"
        )
        #expect(
            KeyboardTap.trace(.scroll(.step(-1)))
                == "key sequence: scroll -> swallow"
        )
    }

    /// Any spelling of a log call, whatever the logger is named. A
    /// helper that logs under another name is not seen.
    private static let logCall =
        #"(?i)(log|print|dump)\w*\(|onLog|sequenceLog|"#
        + #"\.(debug|info|notice|warning|error|fault|critical)\(|"#
        + #"(?<!Self)\.trace\("#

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
            .filter {
                $0.range(of: Self.logCall, options: .regularExpression)
                    != nil
            }
        #expect(
            logs == [
                #"sequenceLog.log("\(Self.trace(decided), "#
                    + #"privacy: .public)")"#,
                #"sequenceLog.log("key sequence: click kept "#
                    + #"by a capture")"#,
            ]
        )
        // The decoded key and its modifiers go to the router alone.
        let uses = body.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter {
                $0.contains(/\b(code|held)\b/)
                    || $0.contains("keyboardEventKeycode")
            }
        #expect(
            uses == [
                "let code = UInt32(event.getIntegerValueField("
                    + ".keyboardEventKeycode))",
                "let held = HotkeyModifiers.held(by: event.flags)",
                "keyCode: code,",
                "held: held,",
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
