import Foundation
import Testing

@testable import KiwiDeskCore

/// A keep of a shared value beside the live profile's own one (#4461):
/// each ends in its own file, whichever was set first, and a value
/// that did not land is never answered as kept.
@Suite("Keep own and shared values (#4461)", .serialized)
@MainActor
struct KeepOwnAndSharedTests {
    private static let wrap = "set_focus_wrap"

    private func ids(_ response: CommandResponse) -> [String] {
        (response.changes?.touched ?? []).map(\.id)
    }

    private func leaves(_ data: JSONValue?, _ key: String) -> [String] {
        (data?.objectValue?[key]?.arrayValue ?? [])
            .compactMap { $0.objectValue?["id"]?.stringValue }
    }

    private func keep(_ core: KiwiCore, _ ids: [String]) -> JSONValue? {
        core.execute(
            KiwiCore.keepSettingsCommand,
            args: ids.map(JSONValue.string)
        ).data
    }

    /// The own value equals the shared one in the file, so it reads as
    /// stored there until the shared one moves.
    @Test("an own value equal to the old shared one is kept beside it")
    func bothAreKept() throws {
        let core = try KeepFixture.core()
        #expect(core.guiConfigStore.load()?.focusWrap == .allScreens)
        let shared = KeepFixture.report(
            core,
            Self.wrap,
            [.string("this_screen"), .string("shared")]
        )
        let own = KeepFixture.report(
            core,
            Self.wrap,
            [.string("all_screens")]
        )
        let leaf = try #require(KeepFixture.leaf(own, "/focus_wrap"))
        #expect(!leaf.stored)
        let named = ids(shared) + ids(own)
        #expect(named == ["/shared/focus_wrap", "/focus_wrap"])
        #expect(Set(leaves(keep(core, named), "kept")) == Set(named))
        #expect(core.guiConfigStore.load()?.focusWrap == .thisScreen)
        #expect(
            try core.profiles.read(name: "Work").focusWrap == .allScreens
        )
        core.loadConfig()
        #expect(core.focusWrap.mode == .allScreens)
    }

    /// Kept on its own, it is stored though the file's shared value
    /// says the same, or the shared one's own keep would move it.
    @Test("an own value is kept alone", arguments: [nil, FocusWrap.off])
    func ownAlone(filed: FocusWrap?) throws {
        let core = try KeepFixture.core()
        var work = try core.profiles.read(name: "Work")
        work.focusWrap = filed
        try core.profiles.save(work)
        KeepFixture.load("Work", core)
        _ = KeepFixture.report(
            core,
            Self.wrap,
            [.string("this_screen"), .string("shared")]
        )
        let own = KeepFixture.report(
            core,
            Self.wrap,
            [.string("all_screens")]
        )
        #expect(ids(own) == ["/focus_wrap"])
        #expect(leaves(keep(core, ids(own)), "kept") == ["/focus_wrap"])
        #expect(core.guiConfigStore.load()?.focusWrap == .allScreens)
        #expect(
            try core.profiles.read(name: "Work").focusWrap == .allScreens
        )
    }

    /// Set first, the own value moved nothing and was not reported; the
    /// shared keep alone would move it in the file.
    @Test("a shared keep writes the own value it would move")
    func sharedKeepHoldsTheOwnValue() throws {
        let core = try KeepFixture.core()
        let own = KeepFixture.report(
            core,
            Self.wrap,
            [.string("all_screens")]
        )
        #expect(own.isSuccess)
        let shared = KeepFixture.report(
            core,
            Self.wrap,
            [.string("off"), .string("shared")]
        )
        #expect(ids(shared) == ["/shared/focus_wrap"])
        _ = keep(core, ids(shared))
        #expect(core.guiConfigStore.load()?.focusWrap == .off)
        #expect(
            try core.profiles.read(name: "Work").focusWrap == .allScreens
        )
    }

    @Test("a gesture bound for all and turned off here keeps both")
    func boundAndUnbound() throws {
        let core = try KeepFixture.core()
        let key = GestureKey(.tap5)
        let bind = KeepFixture.report(
            core,
            "gesture.bind",
            [
                .string("tap5"), .string(""),
                .string("KiwiDesk.cycle_mode()"), .null,
                .string("shared"),
            ]
        )
        let unbind = KeepFixture.report(
            core,
            "gesture.unbind",
            [.string("tap5"), .string("")]
        )
        let named = ids(bind) + ids(unbind)
        #expect(named.count == 2)
        // Alone first: no shared gesture is stored for it to turn off.
        #expect(leaves(keep(core, ids(unbind)), "kept") == ids(unbind))
        #expect(Set(leaves(keep(core, named), "kept")) == Set(named))
        #expect(
            try core.profiles.read(name: "Work")
                .gesture?[KeyLayer.defaultName][key] == .unbound
        )
        let base = try #require(core.guiConfigStore.load())
        #expect(base.gesture[KeyLayer.defaultName][key] != nil)
        #expect(base.gesture[KeyLayer.defaultName][key] != .unbound)
    }

    /// Writing one would end the #1741 crossing with the profile's old
    /// values and replace every live one.
    @Test("a shared tiling value is refused while the crossing is owed")
    func owedCrossingRefuses() throws {
        let core = try KeepFixture.core()
        core.appWideLedger.owed = ["Work": AppWideSettings()]
        let bars = KeepFixture.report(
            core,
            "tiling.set_off_hides_bars",
            [.bool(true), .string("shared")]
        )
        let leaf = try #require(KeepFixture.leaf(bars, "/app_wide/tiling/"))
        #expect(leaf.notKeepable == .notAdopted)
        #expect(leaves(keep(core, ids(bars)), "kept").isEmpty)
        #expect(core.appWide.tilingOffHidesBars)
        #expect(core.appWideLedger.owed != nil)
    }

    @Test("an app-wide write that did not land is not stored")
    func failedWriteIsNotStored() throws {
        let core = try KeepFixture.core()
        let path = core.configDirectory.path
        let manager = FileManager.default
        try manager.setAttributes(
            [.posixPermissions: 0o555],
            ofItemAtPath: path
        )
        defer {
            try? manager.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: path
            )
        }
        #expect(
            !core.setAppWide(persisting: true, retried: false) {
                $0.tilingOffHidesBars = true
            }
        )
        #expect(core.appWide.tilingOffHidesBars)
        #expect(!core.appWideSettled.tilingOffHidesBars)
        // A Settings row's is written by the next write.
        #expect(
            !core.setAppWide(persisting: true) { $0.tilingOffHidesBars = true }
        )
        #expect(core.appWideSettled.tilingOffHidesBars)
    }

    @Test("a kept step length names every profile")
    func stepLengthReachesAll() throws {
        let core = try KeepFixture.core()
        try core.profiles.write(KeepFixture.profile("Other"))
        let step = KeepFixture.report(
            core,
            "scroll_gesture.set_step_length",
            [.number(14)]
        )
        #expect(
            keep(core, ids(step))?.objectValue?["rule_profiles"]
                == .array([.string("Other"), .string("Work")])
        )
    }

    /// A family naming one table and writing another would keep its
    /// name's test green.
    @Test("each family writes the table it names")
    func familiesWriteTheirTable() throws {
        let core = try KeepFixture.core()
        let bound = KeepFixture.report(
            core,
            "gesture.bind",
            [
                .string("tap5"), .string(""),
                .string("KiwiDesk.cycle_mode()"), .null,
            ]
        )
        let gesture = try #require(KeepFixture.leaf(bound, "/gesture/"))
        let edits: [String: ([String], JSONValue?)] = [
            KeepRoot.appRules: (["com.x"], .string("1")),
            KeepRoot.titledAppRules: (["com.x:A"], .string("1")),
            KeepRoot.floatRules: (["com.x"], .bool(true)),
            KeepRoot.tileRules: (["com.x"], .bool(true)),
            KeepRoot.floatAutomatically: ([], .bool(false)),
            KeepRoot.focusWrap: ([], .string("off")),
            KeepRoot.modeCycle: ([], .array([.string("grid")])),
            KeepRoot.spaceHistory: ([], .string("all_screens")),
            KeepRoot.scrollGesture: (["long_swipes"], .bool(false)),
            KeepRoot.gesture: (
                Array(try #require(KeepPointer.path(gesture.id)).dropFirst()),
                gesture.value
            ),
        ]
        let before = try #require(core.ruleReachSnapshot())
        for family in KeepFamily.all {
            let (path, value) = try #require(edits[family.root])
            var after = before
            family.write(
                &after,
                [KeepEdit(path: path, value: value, place: .page)],
                "Work"
            )
            let (old, new) = (tables(before), tables(after))
            #expect(
                new.keys.filter { old[$0] != new[$0] } == [family.table],
                "\(family.root)"
            )
        }
    }

    /// Each reach table's text; an untouched copy shares its storage,
    /// so its text is the same.
    private func tables(_ snapshot: RuleReachSnapshot) -> [String: String] {
        var texts: [String: String] = [:]
        for child in Mirror(reflecting: snapshot).children {
            let isTable = String(describing: type(of: child.value))
                .hasPrefix("RuleReachTable<")
            guard isTable, let label = child.label else { continue }
            texts[label] = String(describing: child.value)
        }
        return texts
    }
}
