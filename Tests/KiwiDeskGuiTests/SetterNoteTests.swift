import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The one English renderer of a setter's note (#3066 ruling 1),
/// total over Core's reasons, and its wiring into the CLI, the MCP
/// server, Core's change report and the Settings resolver.
@Suite("Setter note")
struct SetterNoteTests {
    @Test("every reason renders a sentence of its own")
    func renderIsTotal() {
        let causes = SettingEffect.Reason.allCases.map(SetterNote.cause)
        #expect(causes.allSatisfy { !$0.isEmpty })
        #expect(Set(causes).count == causes.count)
    }

    @Test("a leaf with an effect renders one line, one without none")
    func lineShape() {
        var leaf = TouchedLeaf(
            id: "/settings/kiwishelf/reveal_style",
            owner: .profile,
            notKeepable: nil,
            value: .string("grow")
        )
        #expect(SetterNote.line(for: leaf) == nil)
        leaf.effect = SettingEffect(.noPlate, playsAs: .string("unfold"))
        #expect(
            SetterNote.line(for: leaf)
                == "note: /settings/kiwishelf/reveal_style: grow plays "
                + "as unfold: "
                + SetterNote.cause(of: .noPlate) + "."
        )
        leaf.effect = SettingEffect(.noBarHides)
        #expect(
            SetterNote.line(for: leaf)?.contains("grow has no effect")
                == true
        )
        let report = ChangeReport(profile: nil, touched: [leaf])
        #expect(SetterNote.lines(report).count == 1)
        #expect(SetterNote.lines(nil).isEmpty)
    }

    private func squashed(_ path: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(path)
        return SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        ).split(whereSeparator: \.isWhitespace).joined()
    }

    @Test("each surface takes the one verdict and the one renderer")
    func wiring() throws {
        let needles: [String: [String]] = [
            "Sources/KiwiDesk/CLIMain.swift": [
                "letkind=APIReference.entry(named:command)"
                    + ".map(APIReference.kind(of:))"
                    + "letrequest=kind==.query"
                    + "?CommandRequest(command:command,args:sent)"
                    + ":CommandRequest.reporting(command,args:sent)",
                "fornoteinSetterNote.lines(response.changes){"
                    + "FileHandle.standardError.write(",
            ],
            "Sources/KiwiDesk/MCP/MCPTools+Run.swift": [
                "notes:SetterNote.lines(response.changes)",
                "return([body]+notes).joined(",
            ],
            "Sources/KiwiDesk/MCP/MCPBatch.swift": [
                "[\"\\($0.request.command):ok\"]+$0.notes"
            ],
            "Sources/KiwiDeskCore/Commands/KiwiCore+ChangeReport.swift": [
                "effect:liveSettings.effect(at:path)"
            ],
            "Sources/KiwiDesk/Settings/Components/Bars/BarsGates.swift": [
                "case.kiwishelf(.revealStyle):"
                    + "leteffect=SettingEffectCoverage.effect(of:key,"
                    + "in:settings)"
                    + "returneffect?.reason==.noBarHides",
                "SettingEffectCoverage.effect(of:.kiwishelf(.revealStyle),"
                    + "in:settings)?.reason==.noPlate",
            ],
        ]
        for (path, list) in needles {
            let source = try squashed(path)
            for needle in list {
                #expect(source.contains(needle), "\(path): \(needle)")
            }
        }
    }
}
