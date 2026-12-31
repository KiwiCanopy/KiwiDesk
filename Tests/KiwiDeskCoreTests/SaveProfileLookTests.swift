import Foundation
import Testing

@testable import KiwiDeskCore

/// Which look and switch a save stores, by its door, and that a look of
/// one's own never becomes the shared one (#4520).
extension SharedLookWriteTests {
    /// The crossed core with a stored follower beside Work, and Odd,
    /// whose look is its own, loaded.
    private func oddCore() throws -> KiwiCore {
        let core = try crossedCore()
        try core.persistProfile(named: "Follower", modes: nil)
        try core.profiles.save(profile("Odd", fill: odd))
        load("Odd", core)
        return core
    }

    /// No profile loaded, live wearing the shared look, and a stored
    /// follower.
    private func bareCore() throws -> KiwiCore {
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        connect(core)
        core.crossWith(LookBody(of: core.tiler.settings))
        try core.profiles.write(profile("Follower", look: nil))
        try #require(core.profiles.currentName == nil)
        return core
    }

    private func save(_ core: KiwiCore, _ name: String) -> CommandResponse {
        let answer = core.execute("save_profile", args: [.string(name)])
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        return answer
    }

    private func namesLook(_ answer: CommandResponse) -> Bool {
        answer.data?.objectValue?["replaced_own_values"]?.arrayValue?
            .contains(.string("look")) == true
    }

    private func breakFile(_ core: KiwiCore, _ name: String) throws {
        try Data("{".utf8).write(to: core.profiles.fileURL(name: name))
    }

    /// Runs `body` and expects both copies of the shared look unmoved.
    private func keepingShared(
        _ core: KiwiCore,
        _ body: () throws -> Void
    ) throws {
        let live = try #require(core.sharedLook)
        let stored = try #require(core.guiConfigStore.load()?.look)
        try body()
        #expect(core.sharedLook == live)
        #expect(core.guiConfigStore.load()?.look == stored)
    }

    @Test("an own look saved over a follower is the target's own")
    func ownOverFollower() throws {
        let core = try oddCore()
        let work = try core.profiles.read(name: "Work")
        try keepingShared(core) {
            #expect(!namesLook(save(core, "Follower")))
        }
        let saved = try core.profiles.read(name: "Follower")
        #expect(saved.look == .own)
        #expect(saved.settings.kiwishelf.fillColor == odd)
        #expect(try core.profiles.read(name: "Work") == work)
    }

    @Test("a config of init.lua's keeps a follower a follower")
    func luaOwnedKeepsTheSwitch() throws {
        let core = makeTestCore()
        connect(core)
        try core.profiles.save(profile("Work", look: nil))
        try core.profiles.write(profile("Follower", look: nil))
        try #require(core.sharedLook == nil)
        _ = save(core, "Follower")
        #expect(try core.profiles.read(name: "Follower").look == nil)
    }

    /// The disk's case folding makes both names one file.
    @Test("the loaded profile's name in other letters replaces nothing")
    func otherLettersReplaceNothing() throws {
        let core = try oddCore()
        guard (try? core.profiles.read(name: "odd")) != nil else { return }
        core.tiler.settings.kiwishelf.fillColor = "#112233"
        #expect(!namesLook(save(core, "odd")))
    }

    @Test("an own look saved over another own one is named")
    func ownOverOwn() throws {
        let core = try oddCore()
        try core.profiles.write(profile("Even", fill: "#112233"))
        try keepingShared(core) { #expect(namesLook(save(core, "Even"))) }
        let saved = try core.profiles.read(name: "Even")
        #expect(saved.look == .own)
        #expect(saved.settings.kiwishelf.fillColor == odd)
    }

    @Test("a follower saved over an own look follows and names it")
    func followerOverOwn() throws {
        let core = try crossedCore()
        try core.profiles.write(profile("Even", fill: "#112233"))
        try keepingShared(core) { #expect(namesLook(save(core, "Even"))) }
        let saved = try core.profiles.read(name: "Even")
        #expect(saved.look == nil)
        #expect(core.sharedLook?.isWorn(by: saved.settings) == true)
    }

    /// #1752: a follower's look is the shared one, under any name.
    @Test(
        "a follower's unkept look goes to the shared one",
        arguments: ["Work", "Even", "Travel"]
    )
    func followerWritesTheSharedLook(_ target: String) throws {
        let core = try crossedCore()
        try core.profiles.write(profile("Even", fill: "#112233"))
        core.tiler.settings.kiwishelf.fillColor = odd
        _ = save(core, target)
        #expect(sharedFill(core) == odd)
        #expect(try core.profiles.read(name: target).look == nil)
    }

    @Test("an own look saved under a new name stays out of the shared one")
    func ownUnderANewName() throws {
        let core = try oddCore()
        try keepingShared(core) { _ = save(core, "Travel") }
        #expect(try core.profiles.read(name: "Travel").look == .own)
    }

    @Test(
        "an unreadable loaded profile is no follower",
        arguments: ["Odd", "Travel"]
    )
    func unreadableSource(_ target: String) throws {
        let core = try oddCore()
        try breakFile(core, "Odd")
        try keepingShared(core) { _ = save(core, target) }
        let saved = try core.profiles.read(name: target)
        #expect(saved.look == .own)
        #expect(saved.settings.kiwishelf.fillColor == odd)
    }

    @Test("an unreadable target takes the loaded profile's switch")
    func unreadableTarget() throws {
        let core = try oddCore()
        try breakFile(core, "Follower")
        try keepingShared(core) { _ = save(core, "Follower") }
        #expect(try core.profiles.read(name: "Follower").look == .own)
    }

    @Test(
        "with no profile loaded, the shared look worn is followed",
        arguments: ["Follower", "Travel"]
    )
    func bareFollows(_ target: String) throws {
        let core = try bareCore()
        try keepingShared(core) { _ = save(core, target) }
        #expect(try core.profiles.read(name: target).look == nil)
    }

    @Test(
        "with no profile loaded, another look is the target's own",
        arguments: ["Follower", "Travel"],
        [false, true]
    )
    func bareOwns(_ target: String, wallpaperAlone: Bool) throws {
        let core = try bareCore()
        if wallpaperAlone {
            core.tiler.settings.lookWallpaper = .all("other.png")
        } else {
            core.tiler.settings.kiwishelf.fillColor = odd
        }
        try keepingShared(core) { _ = save(core, target) }
        #expect(try core.profiles.read(name: target).look == .own)
    }

    @Test(
        "a rename keeps the switch and the shared look",
        arguments: ["Odd", "Work"]
    )
    func renameKeepsTheSwitch(_ name: String) throws {
        let core = try oddCore()
        load(name, core)
        let look = try core.profiles.read(name: name).look
        try keepingShared(core) {
            let answer = core.execute(
                "rename_profile",
                args: [.string(name), .string("Renamed")]
            )
            #expect(answer.isSuccess, "\(answer.error ?? "")")
        }
        #expect(try core.profiles.read(name: "Renamed").look == look)
        #expect(core.profiles.currentName == "Renamed")
    }
}
