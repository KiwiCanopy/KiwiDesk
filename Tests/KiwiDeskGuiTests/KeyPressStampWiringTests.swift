import Foundation
import Testing

/// Pins the #3914 key-press delivery path, which no behavior test
/// reds on: `KeyPressActivationBounceTests` inject their own
/// `lastKeyPress`, and `KeyPressStampTapTests` build a tap on a
/// private stamp. So the stamp the live tap writes and the stamp
/// boot reads must be one, and both lines are scanned here.
///
/// Needles, against comment-stripped source:
/// 1. `armMachineSeams()` wires `pressedActivation.lastKeyPress`
///    to the keybinding manager's `lastKeyPress()`.
/// 2. the manager's live tap factory hands `KeyboardTap.live` its
///    own `keyPressStamp`, and `lastKeyPress()` reads that stamp.
///
/// Lives in the GUI test target because `SourceScan` does.
@Suite("Key-press stamp wiring (#3914)", .tags(.census))
struct KeyPressStampWiringTests {
    private func source(_ path: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(path)
        let source = try SourceScan.strippedSource(at: url)
        try #require(!source.isEmpty)
        return source
    }

    private func matches(_ source: String, _ pattern: String) -> Bool {
        source.range(of: pattern, options: .regularExpression) != nil
    }

    @Test("boot wires the activation record to the manager's stamp")
    func bootReadsTheManager() throws {
        let boot = try source(
            "Sources/KiwiDeskCore/App/KiwiCore+BootSeams.swift"
        )
        let body = try SourceScan.functionBody(
            of: "armMachineSeams",
            in: "KiwiCore+BootSeams.swift",
            under: "App"
        )
        let pattern =
            #"pressedActivation\.lastKeyPress\s*=\s*\{\s*"#
            + #"\[weak self\]\s*in\s*self\?\.keys\.lastKeyPress\(\)\s*\}"#
        #expect(
            matches(body, pattern),
            Comment(
                rawValue: "armMachineSeams no longer feeds lastKeyPress "
                    + "from the keyboard tap's stamp: every ⌘Tab after "
                    + "a placement is bounced again (#3914)."
            )
        )
        #expect(boot.components(separatedBy: "lastKeyPress =").count == 2)
        // The ledger opens the stamp's gate at each placement.
        #expect(
            matches(
                body,
                #"tiler\.placements\.onStamp\s*=\s*\{\s*"#
                    + #"\[weak self\]\s*in\s*self\?\.placementWillWrite\(\)"#
                    + #"\s*\}"#
            ),
            Comment(rawValue: "armMachineSeams no longer opens the gate.")
        )
        #expect(boot.components(separatedBy: "onStamp =").count == 2)
    }

    @Test("the live tap writes the stamp the manager reads")
    func oneStamp() throws {
        let manager = try source(
            "Sources/KiwiDeskCore/Keys/KeybindingManager.swift"
        )
        #expect(
            matches(
                manager,
                #"KeyboardTap\.live\([\s\S]{0,120}?"#
                    + #"pressStamp:\s*keyPressStamp"#
            ),
            Comment(rawValue: "The live tap no longer writes the stamp.")
        )
        let sides = try source(
            "Sources/KiwiDeskCore/Keys/KeybindingManager+Sides.swift"
        )
        #expect(
            matches(
                sides,
                #"func lastKeyPress\(\)[\s\S]{0,120}?"#
                    + #"keyPressStamp\.reading\(now:\s*pressClock\(\)\)"#
            ),
            Comment(rawValue: "lastKeyPress() no longer reads the stamp.")
        )
        // No second stamp a reader could drift onto.
        let tap = try source("Sources/KiwiDeskCore/Keys/KeyboardTap.swift")
        let stamp = try source(
            "Sources/KiwiDeskCore/Keys/KeyPressStamp.swift"
        )
        #expect(!stamp.contains("static let shared"))
        #expect(!tap.contains("pressStamp: KeyPressStamp ="))
    }

    @Test("the tap's disabled branch re-enables through the gate")
    func timeoutBranchHonoursTheGate() throws {
        let tap = try source("Sources/KiwiDeskCore/Keys/KeyboardTap.swift")
        let branch = try #require(
            tap.range(
                of: #"if type == \.tapDisabledByTimeout[\s\S]*?return pass"#,
                options: .regularExpression
            )
        )
        let body = String(tap[branch])
        #expect(body.contains("reenableAfterTimeout {"))
        // No bare re-enable beside the gate's.
        #expect(!body.contains("enable: true"))
    }

    @Test("a fired binding stamps in firePress alone (#3919)")
    func oneBindingWriter() throws {
        let core = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var writers: [String] = []
        for file in try SourceScan.censusSources(under: core) {
            let text = try SourceScan.strippedSource(at: file)
            let count =
                text.components(separatedBy: "keyPressStamp.note(")
                .count - 1
            writers += Array(repeating: file.lastPathComponent, count: count)
        }
        #expect(writers == ["KeybindingManager+HoldGlide.swift"])
        let glide = try source(
            "Sources/KiwiDeskCore/Keys/KeybindingManager+HoldGlide.swift"
        )
        #expect(
            matches(
                glide,
                #"func firePress\([^{]*\{\s*"#
                    + #"keyPressStamp\.note\(pressClock\(\)\)"#
            ),
            Comment(rawValue: "firePress no longer stamps first.")
        )
    }
}
