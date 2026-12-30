import Foundation
import Testing

@testable import KiwiDeskCore

/// A keep after a command dropped the live profile's own value, as
/// `gesture.restore_defaults` does (#4363).
@Suite("Keep a dropped own value (#4363)", .serialized)
@MainActor
struct KeepDroppedOwnTests {
    private let pad = GestureKey(.tap3)

    private var seed: GestureAction? {
        GestureSeeds.seeds(on: .standard)[pad]
    }

    /// Work holds `own` for the pad, and the file's shared value is
    /// `shared`; both live.
    private func makeCore(
        own: GestureEntry,
        shared: GestureEntry? = nil
    ) throws -> KiwiCore {
        let core = try KeepFixture.core()
        var profile = KeepFixture.profile("Work")
        profile.gesture = LayerGestures(
            defaultLayer: GestureMap([pad: own])
        )
        try core.profiles.save(profile)
        var file = try #require(core.guiConfigStore.load())
        file.gesture[KeyLayer.defaultName][pad] = shared
        try core.guiConfigStore.save(file)
        load(core)
        return core
    }

    private func load(_ core: KiwiCore) {
        core.loadConfig()
        KeepFixture.load("Work", core)
    }

    private func restore(_ core: KiwiCore) -> [TouchedLeaf] {
        KeepFixture.report(
            core,
            KiwiCore.restoreGesturesCommand,
            [.string("trackpad")]
        ).changes?.touched ?? []
    }

    private func keep(_ core: KiwiCore, _ leaves: [TouchedLeaf]) {
        let answer = core.execute(
            KiwiCore.keepSettingsCommand,
            args: leaves.map { .string($0.id) }
        )
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        let kept = answer.data?.objectValue?["kept"]?.arrayValue
        #expect(kept?.count == leaves.count, "\(answer)")
    }

    private func stored(_ core: KiwiCore) throws -> GestureEntry? {
        try core.profiles.read(name: "Work")
            .gesture?[KeyLayer.defaultName][pad]
    }

    @Test("the file's entry goes with the live one")
    func entryGoes() throws {
        let core = try makeCore(own: .unbound)
        try #require(core.mouse.gestures.resolved[pad] == nil)
        let leaves = restore(core)
        #expect(leaves.count == 1, "\(leaves)")
        #expect(leaves.allSatisfy { $0.owner == .profile && !$0.stored })
        keep(core, leaves)
        #expect(try stored(core) == nil)
        load(core)
        #expect(core.mouse.gestures.resolved[pad] == seed)
    }

    /// The restore moved no value, so only the entry tells.
    @Test("one equal to the shared value is reported and goes")
    func equalEntryGoes() throws {
        let core = try makeCore(own: .bound(try #require(seed)))
        try #require(try stored(core) != nil)
        let leaves = restore(core)
        #expect(leaves.count == 1, "\(leaves)")
        #expect(leaves.allSatisfy { !$0.stored })
        keep(core, leaves)
        #expect(try stored(core) == nil)
        #expect(core.keepJudge().storedOwn.isEmpty)
    }

    /// The shared value restored before it stays unkept and unwritten:
    /// the keep named the profile's alone.
    @Test("an unkept shared value is not written with it")
    func sharedStaysPending() throws {
        let core = try makeCore(own: .unbound, shared: .unbound)
        _ = core.execute(
            KiwiCore.restoreGesturesCommand,
            args: [.string("trackpad"), .string("shared")]
        )
        let leaves = restore(core)
        #expect(leaves.count == 1, "\(leaves)")
        #expect(leaves.allSatisfy { $0.owner == .profile })
        keep(core, leaves)
        #expect(try stored(core) == .bound(try #require(seed)))
        let file = try #require(core.guiConfigStore.load())
        #expect(file.gesture[KeyLayer.defaultName][pad] == .unbound)
        load(core)
        #expect(core.mouse.gestures.resolved[pad] == seed)
    }

    @Test("a switch to a profile without the entry reports none")
    func switchReportsNoDrop() throws {
        let core = try makeCore(own: .bound(try #require(seed)))
        try core.profiles.save(KeepFixture.profile("Home"))
        let answer = KeepFixture.report(
            core,
            "load_profile",
            [.string("Home")]
        )
        #expect(answer.isSuccess, "\(answer)")
        let ids = (answer.changes?.touched ?? []).map(\.id)
        #expect(!ids.contains { $0.hasPrefix("/gesture/") }, "\(ids)")
    }

    /// The file holds an own value live never had: another program's
    /// edit, or a save over an existing profile.
    @Test("an entry no restore dropped stays")
    func fileOnlyEntryStays() throws {
        let core = try KeepFixture.core()
        var profile = try core.profiles.read(name: "Work")
        profile.gesture = LayerGestures(
            defaultLayer: GestureMap([pad: .unbound])
        )
        try core.profiles.write(profile)
        _ = core.execute(
            KiwiCore.keepSettingsCommand,
            args: [.string("/gesture/default/\(pad.spelling)")]
        )
        #expect(try stored(core) == .unbound)
    }
}
