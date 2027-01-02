import Foundation
import Testing

@testable import KiwiDeskCore

/// The gap commands' `"border"` (#4608), and the one pass a border
/// write runs where a gap follows it.
@Suite("Gap commands and the border (#4608)", .serialized)
@MainActor
struct GapBorderCommandTests {
    private let core = makeTestCore()

    private var general: GapSetting { core.tiler.settings.gapsGlobal }

    private func passes(_ command: String, _ args: [JSONValue]) -> UInt64 {
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        #expect(core.execute(command, args: args).isSuccess, "\(command)")
        let counts = meter.snapshot(reset: false).counts
        return UInt64(counts.retiles + counts.passesHeld)
    }

    @Test("\"border\" follows with both groups and keeps the numbers")
    func wordFollows() {
        core.tiler.settings.gapsGlobal = .uniform(8)
        #expect(
            core.execute("set_gap_global", args: [.string("border")])
                .isSuccess
        )
        var expected = GapSetting.uniform(8)
        expected.border = .init(outer: true, inner: true)
        #expect(general == expected)
    }

    @Test("a table says it for one group")
    func tableFollows() {
        let table = JSONValue.object([
            "outer": .string("border"), "inner": .number(8),
        ])
        #expect(core.execute("set_gap_global", args: [table]).isSuccess)
        #expect(general.border == .init(outer: true))
        #expect(general.inner == .init(horizontal: 8, vertical: 8))
    }

    @Test("a group's number fills the edges the table leaves out")
    func groupNumberFills() {
        let table = JSONValue.object([
            "outer": .number(4), "top": .number(9),
        ])
        #expect(core.execute("set_gap_global", args: [table]).isSuccess)
        #expect(
            general.outer == .init(top: 9, bottom: 4, left: 4, right: 4)
        )
        #expect(general.inner == .init())
    }

    @Test("the exported log names the gap that follows")
    func logNamesTheGroup() {
        core.execute(
            "set_gap_global",
            args: [.object(["outer": .string("border")])]
        )
        #expect(
            core.changedSettingsLines.contains {
                $0.hasSuffix("/gap/global/border = [\"outer\"]")
            }
        )
    }

    @Test("numbers end the choice")
    func numbersEndIt() {
        core.tiler.settings.gapsGlobal.border = .init(
            outer: true,
            inner: true
        )
        #expect(
            core.execute("set_gap_global", args: [.number(6)]).isSuccess
        )
        #expect(general == .uniform(6))
        core.tiler.settings.gapsGlobal.border.outer = true
        core.tiler.settings.gapsOverride["1"] = .uniform(3)
        core.tiler.settings.gapsOverride["1"]?.border.inner = true
        #expect(core.execute("border.fit_gaps", args: []).isSuccess)
        #expect(general == .uniform(5))
        #expect(
            core.tiler.settings.gapsOverride["1"]?.border.inner == true
        )
    }

    @Test("a Space's own choice stands on the numbers it had")
    func overrideBeneath() {
        core.tiler.settings.gapsGlobal = .uniform(8)
        let args: [JSONValue] = [.string("1"), .string("border")]
        #expect(core.execute("set_gap_override", args: args).isSuccess)
        let own = core.tiler.settings.gapsOverride["1"]
        #expect(own?.outer == GapSetting.uniform(8).outer)
        #expect(own?.border == .init(outer: true, inner: true))
        #expect(general.border == .init())
    }

    private nonisolated static let refused: [JSONValue] = [
        .string("borders"), .string("Border"), .string(""),
        .string("nan"), .string("inf"), .bool(true), .null,
        .array([.string("border")]),
        .object(["outer": .string("wide")]),
        .object(["inner": .bool(true)]),
        .object(["top": .string("border")]),
        .object(["inner_vertical": .string("border")]),
        .object(["left": .string("wide")]),
        .object(["iner": .string("border")]),
        .object(["outer": .string("border"), "top": .number(3)]),
        .object([
            "inner": .string("border"), "inner_horizontal": .number(3),
        ]),
    ]

    @Test(
        "every other word is refused and changes nothing",
        arguments: refused
    )
    func refusedWords(value: JSONValue) {
        let before = core.tiler.settings
        #expect(!core.execute("set_gap_global", args: [value]).isSuccess)
        #expect(
            !core.execute("set_gap_override", args: [.string("1"), value])
                .isSuccess
        )
        #expect(core.tiler.settings == before)
    }

    // MARK: - One pass, only where a gap moves

    @Test("a border write runs a pass where a gap follows it")
    func followingGapRunsAPass() {
        #expect(passes("border.set_width", [.number(6)]) == 0)
        core.tiler.settings.gapsGlobal.border.outer = true
        #expect(passes("border.set_width", [.number(7)]) == 1)
        #expect(core.commandSizing == .allSpringSized)
        #expect(passes("border.set_glow", [.bool(true)]) == 1)
        #expect(passes("border.set_enabled", [.bool(false)]) == 1)
    }

    @Test("a border write that moves no gap only repaints")
    func sameGapsRepaint() {
        core.tiler.settings.gapsGlobal.border = .init(
            outer: true,
            inner: true
        )
        let width = Double(core.tiler.settings.borderStyle.width)
        #expect(passes("border.set_width", [.number(width)]) == 0)
        #expect(
            passes("border.set_focused_color", [.string("#112233")]) == 0
        )
        // The width rounds up to the same whole point.
        #expect(passes("border.set_width", [.number(width - 0.5)]) == 0)
        // An unfocused border widens the inner gap alone.
        core.tiler.settings.gapsGlobal.border.inner = false
        #expect(passes("border.set_unfocused_enabled", [.bool(true)]) == 0)
        // With the border off, its shape moves nothing.
        core.tiler.settings.borderStyle.enabled = false
        #expect(passes("border.set_width", [.number(12)]) == 0)
    }

    @Test("a Space's own following gap runs the pass alone")
    func overrideRunsAPass() {
        core.tiler.settings.gapsOverride["1"] = .uniform(3)
        #expect(passes("border.set_width", [.number(6)]) == 0)
        core.tiler.settings.gapsOverride["1"]?.border.inner = true
        #expect(passes("border.set_width", [.number(9)]) == 1)
    }
}
