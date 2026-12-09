import Foundation
import Testing

/// The hand-off of a shown Space's float lanes from the raise to the
/// drain (#3826), which no unit test reaches: a fixture's elements
/// are the test process's own, so `performZOrderSequence` raises
/// them on the main actor and never builds a drain, and the
/// behaviour suite (`ShownAreaFloatRaiseTests`) reads only the echo
/// stamp written before the sequence runs. `ZOrderDrainLaneTests`
/// holds what the drain does with a lane; this holds that one
/// arrives.
///
/// A presence scan over comment-stripped source with whitespace
/// removed, so a reflow passes. It trades seeing the argument's
/// value: a right call handed the wrong lanes still passes.
@Suite("Z-order lane wiring (#3826)")
struct ZOrderLaneWiringTests {

    private func body(
        of function: String,
        in file: String,
        _ path: StaticString = #filePath
    ) throws -> String {
        let url = SourceScan.repoRoot(from: "\(path)")
            .appendingPathComponent("Sources/KiwiDeskCore/Commands")
            .appendingPathComponent(file)
        let characters = Array(
            SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
        )
        let marker = Array("func \(function)(")
        guard
            let start = (0...(characters.count - marker.count))
                .first(where: {
                    Array(characters[$0..<($0 + marker.count)])
                        == marker
                })
        else {
            Issue.record("\(function) not found in \(file)")
            return ""
        }
        var cursor = start + marker.count - 1
        guard
            SourceScan.balanced(
                characters,
                from: &cursor,
                open: "(",
                close: ")"
            ) != nil
        else {
            Issue.record("\(function): signature not balanced")
            return ""
        }
        while cursor < characters.count, characters[cursor] != "{" {
            cursor += 1
        }
        let text =
            SourceScan.balanced(
                characters,
                from: &cursor,
                open: "{",
                close: "}"
            ) ?? ""
        #expect(!text.isEmpty, "\(function) has an empty body")
        return text.filter { !$0.isWhitespace }
    }

    @Test("The float raise hands its lanes to the sequence")
    func raiseHandsTheLanes() throws {
        let raise = try body(
            of: "raiseFloatsAndSticky",
            in: "KiwiCore+ZOrderFloats.swift"
        )
        #expect(raise.contains("lanes:lanes"))
    }

    @Test("The sequence raises, drains and orders every lane")
    func sequenceCarriesTheLanes() throws {
        let sequence = try body(
            of: "performZOrderSequence",
            in: "KiwiCore+ZOrderSequence.swift"
        )
        // Own lane floats raise on the main actor with the targets.
        #expect(sequence.contains("targets+lanes.flatMap(\\.pairs)"))
        // A lanes-only sequence, the focused Space holding no float,
        // still drains.
        #expect(
            sequence.contains("!foreign.isEmpty||!foreignLanes.isEmpty")
        )
        #expect(sequence.contains("lanes:foreignLanes"))
        #expect(
            sequence.contains("(foreign+foreignLanes.flatMap(\\.pairs))")
        )
    }

    @Test("The drain is built with one Lane per raise lane")
    func drainTakesTheLanes() throws {
        let drain = try body(
            of: "zOrderDrain",
            in: "KiwiCore+ZOrderSequence.swift"
        )
        #expect(drain.contains("targets+lanes.flatMap(\\.pairs)"))
        #expect(
            drain.contains(
                "lanes:lanes.map{ZOrderDrain.Lane("
                    + "order:$0.pairs.map(\\.0),floor:$0.floor)}"
            )
        )
    }
}
