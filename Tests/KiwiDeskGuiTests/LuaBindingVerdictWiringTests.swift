import Foundation
import Testing

/// A Lua binding row asks Core whether its Lua compiles when the
/// edit is committed — the row appearing, its well closing, a Save
/// under it — and never per keystroke
/// (#2574 ▸ Ruling). The warning reads that verdict alone.
@Suite("Lua binding row verdict wiring (#2574)")
struct LuaBindingVerdictWiringTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
    private static let dir = "Sources/KiwiDesk/Settings/Components/Lua/"

    private func flat(_ file: String) throws -> String {
        try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(Self.dir + file)
        )
        .split(whereSeparator: \.isWhitespace).joined()
    }

    @Test("Each commit point asks for the verdict")
    func commitPointsJudge() throws {
        let group = try flat("AdvancedLuaGroup.swift")
        #expect(
            group.occurrences(
                of: ".onChange(of:model.nav.luaWell){was,_in"
                    + "ifletwas{judge(was.id)}}"
            ) == 1
        )
        let row = try flat("AdvancedLuaGroup+Row.swift")
        #expect(
            row.occurrences(of: ".onAppear{judge(value.id)}")
                == 1
        )
        #expect(row.occurrences(of: "deadWarning(value)") == 1)
    }

    /// The judge asks Core, and nothing judges on a text change.
    @Test("The verdict is Core's, never per keystroke")
    func verdictIsCoresAtCommit() throws {
        let verdict = try flat("AdvancedLuaGroup+Verdict.swift")
        #expect(
            verdict.occurrences(of: "model.core.shortcutLuaProblem(lua)") == 1
        )
        for file in [
            "AdvancedLuaGroup.swift", "AdvancedLuaGroup+Row.swift",
            "AdvancedLuaGroup+Verdict.swift",
        ] {
            let source = try flat(file)
            #expect(
                source.occurrences(of: "judge(") == expectedJudges[file],
                "\(file) judges at an unlisted point"
            )
        }
    }

    /// Core is asked in one place, and the verdict is written only
    /// there: a keystroke check that skips `judge` still reds.
    @Test("One door to Core, one write of the verdict")
    func oneDoorOneWrite() throws {
        let files = [
            "AdvancedLuaGroup.swift", "AdvancedLuaGroup+Row.swift",
            "AdvancedLuaGroup+Verdict.swift",
        ]
        let all = try files.map(flat).joined()
        #expect(all.occurrences(of: "shortcutLuaProblem(") == 2)
        #expect(all.occurrences(of: "verdicts[") == 2)
        #expect(all.occurrences(of: "verdicts[id]=LuaVerdict(") == 1)
        let verdict = try flat("AdvancedLuaGroup+Verdict.swift")
        #expect(verdict.occurrences(of: "verdicts[id]=LuaVerdict(") == 1)
    }

    /// On the line's own stack: a modifier on the editor goes with it.
    @Test("a sequence's Lua key is judged at the same points")
    func sequenceKeyJudged() throws {
        let row = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Keybindings/"
                    + "Sequences/SequenceNodeRow.swift"
            )
        ).filter { !$0.isWhitespace }
        #expect(
            row.contains(
                ".id(node.id.uuidString).onAppear{judge()}"
                    + ".onChange(of:model.nav.luaWell){was,_in"
                    + "ifwas?.id==node.id{judge()}}"
            )
        )
        #expect(row.occurrences(of: "judge()") == 2)
    }

    /// The call sites above plus the declaration.
    private let expectedJudges = [
        "AdvancedLuaGroup.swift": 1,
        "AdvancedLuaGroup+Row.swift": 1,
        "AdvancedLuaGroup+Verdict.swift": 1,
    ]
}
