import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The one split of the user's own profiles from the Starter
/// (#3644 ▸ Profiles page split rulings 2 and 4): which Starter
/// file stands for every Starter file, and the verdict a desk
/// gets before and after the first save.
@Suite("Starter row and own profiles (#3644)", .serialized)
@MainActor
struct StarterRowTests {
    private let builtIn = Display(
        id: DisplayID(1),
        name: "BUILTIN",
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
    )
    private let external = Display(
        id: DisplayID(2),
        name: "EXTERNAL",
        frame: CGRect(x: 1440, y: 0, width: 2560, height: 1440)
    )
    private let other = Display(
        id: DisplayID(3),
        name: "OTHER",
        frame: CGRect(x: 1440, y: 0, width: 1920, height: 1080)
    )

    private func core(_ tag: String) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3644-\(tag)-\(UUID())")
        )
        try core.guiConfigStore.save(GuiConfig())
        return core
    }

    private func profile(
        _ name: String,
        monitors: [String],
        starter: Bool,
        more: [[String]] = []
    ) -> Profile {
        var profile = Profile(
            name: name,
            monitorSets: ([monitors] + more).map(MonitorSet.init),
            spaceModes: ["1": .bsp],
            settings: TilingSettings(),
            savedAt: Date(timeIntervalSince1970: 1_780_000_000)
        )
        profile.isStarterSetup = starter
        return profile
    }

    @Test("own names leave every Starter file out")
    func ownNames() throws {
        let core = try core("own")
        let manager = core.profiles
        #expect(!manager.hasOwnProfile)
        try manager.write(
            profile("Laptop", monitors: ["A:1x1"], starter: true)
        )
        #expect(manager.profileSplit(connected: 1).own.isEmpty)
        #expect(!manager.hasOwnProfile)
        try manager.write(profile("Desk", monitors: ["B:1x1"], starter: false))
        #expect(manager.profileSplit(connected: 1).own == ["Desk"])
        #expect(manager.hasOwnProfile)
        // A file that does not decode counts as the user's own.
        try Data("{".utf8).write(
            to: manager.directory.appendingPathComponent("Broken.json")
        )
        #expect(manager.profileSplit(connected: 1).own == ["Broken", "Desk"])
    }

    @Test("an unreadable file alone is a profile of the user's own")
    func unreadableIsOwn() throws {
        let manager = try core("broken").profiles
        try manager.write(
            profile("Laptop", monitors: ["A:1x1"], starter: true)
        )
        try Data("{".utf8).write(
            to: manager.directory.appendingPathComponent("Broken.json")
        )
        #expect(manager.hasOwnProfile)
    }

    /// Each rung's own tie-break: a used file among those knowing the
    /// count, the highest count's last use, and only Starter files.
    @Test("the Starter row's tie-breaks")
    func starterRowTieBreaks() throws {
        let manager = try core("ties").profiles
        let one = try manager.write(
            profile("A", monitors: ["A:1x1", "B:1x1"], starter: true)
        )
        let two = try manager.write(
            profile("B", monitors: ["A:1x1", "C:1x1"], starter: true)
        )
        #expect(manager.profileSplit(connected: 2).starter == "A")
        manager.recordLastUsed(two, count: 2)
        #expect(manager.profileSplit(connected: 2).starter == "B")
        let three = try manager.write(
            profile(
                "C",
                monitors: ["A:1x1", "B:1x1", "C:1x1"],
                starter: true
            )
        )
        manager.recordLastUsed(one, count: 2)
        manager.recordLastUsed(three, count: 3)
        #expect(manager.profileSplit(connected: 4).starter == "C")
        let own = profile("0wn", monitors: ["Z:1x1"], starter: false)
        #expect(manager.starterRow(connected: 9, among: [own]) == nil)
    }

    /// The loaded one, else one knowing the count, else the one
    /// last used, else the first by name.
    @Test("one Starter row stands for every Starter file")
    func starterRowRule() throws {
        let core = try core("row")
        let manager = core.profiles
        #expect(manager.profileSplit(connected: 1).starter == nil)
        try manager.write(profile("A", monitors: ["A:1x1"], starter: true))
        let pair = try manager.write(
            profile("B", monitors: ["A:1x1", "B:1x1"], starter: true)
        )
        try manager.write(profile("Mine", monitors: ["C:1x1"], starter: false))
        #expect(manager.profileSplit(connected: 2).starter == "B")
        #expect(manager.profileSplit(connected: 1).starter == "A")
        #expect(manager.profileSplit(connected: 3).starter == "A")
        manager.recordLastUsed(pair, count: 2)
        #expect(manager.profileSplit(connected: 3).starter == "B")
        let loaded = core.execute("load_profile", args: [.string("A")])
        #expect(loaded.isSuccess)
        #expect(manager.profileSplit(connected: 2).starter == "A")
    }

    /// While the desk is only the Starter, the verdict names the
    /// Starter's recompose, never a preselection the change skips.
    @Test("a newcomer's verdict is the Starter's recompose")
    func newcomerVerdict() throws {
        let core = try core("newcomer")
        core.handle(.displaysChanged([builtIn, external]))
        core.seedFirstRunStarterProfile()
        let starter = try #require(core.profiles.currentName)
        #expect(
            core.execute("load_profile", args: [.string(starter)])
                .isSuccess
        )
        core.handle(.displaysChanged([builtIn]))
        core.handle(.displaysChanged([builtIn, other]))
        #expect(core.preselectedProfile(count: 2) != nil)
        guard
            case .builtInStandard(let name, _) = core.profileVerdict(
                activeBinding: nil
            ).verdict
        else {
            Issue.record("not the Starter's recompose")
            return
        }
        #expect(name == StarterSetup.name)
    }

    /// The running profile on a count nobody used: the window's
    /// preselection runs it with the suggested arrangement.
    @Test("the running profile reads as a suggestion")
    func suggestedVerdict() throws {
        let core = try core("suggested")
        core.handle(.displaysChanged([builtIn]))
        #expect(
            core.execute("save_profile", args: [.string("Mine")])
                .isSuccess
        )
        core.handle(.displaysChanged([builtIn, external]))
        #expect(core.profiles.lastProfile(count: 2) == nil)
        #expect(core.profiles.currentName == "Mine")
        #expect(
            core.profileVerdict(activeBinding: nil).verdict
                == .suggested(name: "Mine")
        )
    }

    /// The confirm's flag runs the forget's own drop on a copy.
    @Test("a forget takes the arrangement only with its count's last setup")
    func forgetTakesArrangement() {
        let both = profile(
            "P",
            monitors: ["A:1x1"],
            starter: false,
            more: [["A:1x1", "B:1x1"], ["A:1x1", "C:1x1"]]
        )
        let pairs = ["A:1x1", "B:1x1"]
        #expect(!KiwiCore.forgetTakesArrangement(pairs, from: both))
        #expect(KiwiCore.forgetTakesArrangement(["A:1x1"], from: both))
        let only = profile("Q", monitors: ["A:1x1"], starter: false)
        #expect(!KiwiCore.forgetTakesArrangement(["A:1x1"], from: only))
        #expect(!KiwiCore.forgetTakesArrangement(["Z:1x1"], from: both))
    }
}
