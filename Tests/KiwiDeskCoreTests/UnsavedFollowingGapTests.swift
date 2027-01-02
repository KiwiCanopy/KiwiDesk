import Foundation
import Testing

@testable import KiwiDeskCore

/// The number beneath a gap that follows the border shows nowhere,
/// so it is unsaved only while one side does not follow (#4608).
@Suite("Unsaved numbers beneath following gaps (#4608)", .serialized)
@MainActor
struct UnsavedFollowingGapTests {
    private static let top = "/settings/gap/global/outer/top"
    private static let inner = "/settings/gap/global/inner/horizontal"

    /// The live profile with its own look, then one wearing the
    /// shared look; each stores gaps of 10 pt.
    private func cores() throws -> [KiwiCore] {
        let own = try KeepFixture.core()
        try own.profiles.save(KeepFixture.profile("Odd"))
        KeepFixture.load("Odd", own)
        return [own, try KeepFixture.core()]
    }

    private func setGaps(_ value: JSONValue, _ core: KiwiCore) {
        #expect(core.execute("set_gap_global", args: [value]).isSuccess)
    }

    private func save(_ core: KiwiCore, space: SpaceID = "1") throws {
        let name = try #require(core.profiles.currentName)
        try core.persistProfile(named: name, modes: [space: .bsp])
        #expect(core.unsavedLiveSettings() == nil)
    }

    /// Whether the one judgement calls `pointer` stored, as a change
    /// report and `keep_settings` read it.
    private func isStored(_ pointer: String, _ core: KiwiCore) throws -> Bool {
        let judge = core.keepJudge(live: core.keepDocument, judging: [])
        let path = try #require(KeepPointer.path(pointer))
        return try #require(judge.verdict(of: path)).stored
    }

    @Test("followed on both sides, the number beneath is not listed")
    func bothFollow() throws {
        for core in try cores() {
            setGaps(.string("border"), core)
            try save(core)
            setGaps(.number(5), core)
            setGaps(.string("border"), core)
            #expect(core.tiler.settings.gapsGlobal.outer.top == 5)
            #expect(core.unsavedLiveSettings() == nil)
            #expect(try isStored(Self.top, core))
        }
    }

    @Test("a number over a stored choice is listed, and put back")
    func liveNumbers() throws {
        for core in try cores() {
            setGaps(.string("border"), core)
            try save(core)
            setGaps(
                .object(["outer": .string("border"), "inner": .number(7)]),
                core
            )
            let unsaved = try #require(core.unsavedLiveSettings())
            #expect(unsaved.leaves[Self.inner] != nil)
            #expect(unsaved.saved.gapsGlobal.inner.horizontal == 10)
            #expect(unsaved.saved.gapsGlobal.border.inner)
            #expect(try !isStored(Self.inner, core))
        }
    }

    @Test("a choice over stored numbers lists the number it changed")
    func storedNumbers() throws {
        for core in try cores() {
            setGaps(.number(5), core)
            setGaps(.string("border"), core)
            let unsaved = try #require(core.unsavedLiveSettings())
            #expect(unsaved.leaves[Self.top] != nil)
            #expect(unsaved.saved.gapsGlobal == .uniform(10))
            #expect(try !isStored(Self.top, core))
        }
    }

    /// A Space's own choice answers for its own numbers, whatever the
    /// general gaps do and whatever word the Space is named.
    @Test(
        "a Space's own gaps are judged by its own choice",
        arguments: ["2", "outer", "border"]
    )
    func spaceOverride(name: String) throws {
        let core = try KeepFixture.core()
        let space = SpaceID(name)
        try core.profiles.save(
            Profile(
                name: "Odd",
                monitorSets: [MonitorSet(monitors: ["A:100x100"])],
                spaces: [space],
                spaceModes: [space: .bsp],
                settings: TilingSettings(),
                look: .own
            )
        )
        KeepFixture.load("Odd", core)
        func setOwn(_ value: JSONValue) {
            let args: [JSONValue] = [.string(name), value]
            #expect(
                core.execute("set_gap_override", args: args).isSuccess
            )
        }
        let top = "/settings/gap/override/\(name)/outer/top"
        setGaps(.string("border"), core)
        setOwn(.number(8))
        try save(core, space: space)
        // Plain numbers on both sides, under general gaps that follow.
        setOwn(.number(6))
        #expect(try !isStored(top, core))
        #expect(core.unsavedLiveSettings()?.leaves[top] != nil)
        setOwn(.string("border"))
        try save(core, space: space)
        setOwn(.number(4))
        setOwn(.string("border"))
        #expect(core.tiler.settings.gapsOverride[space]?.outer.top == 4)
        #expect(core.unsavedLiveSettings() == nil)
        #expect(try isStored(top, core))
    }
}
