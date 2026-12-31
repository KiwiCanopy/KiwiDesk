import Foundation
import Testing

@testable import KiwiDeskCore

/// The Space overview's app-wide values and verbs (#4528).
@Suite("space_overview.* (#4528)")
@MainActor
struct SpaceOverviewSettingsTests {
    // MARK: - The size

    @Test(
        "a size reads as points or a share, each clamped",
        arguments: [
            (JSONValue.number(400), SpaceOverviewSize.points(400)),
            (.number(40), .points(100)),
            (.string("60%"), .share(0.6)),
            (.string("5%"), .share(0.3)),
            (.string("100%"), .share(0.8)),
        ]
    )
    func sizes(_ value: JSONValue, _ size: SpaceOverviewSize) {
        let core = makeTestCore()
        let answer = core.execute(
            "space_overview.set_space_size",
            args: [value]
        )
        #expect(answer.isSuccess)
        #expect(core.appWide.spaceOverviewSize == size)
    }

    @Test(
        "a size of zero, below it or in no shape is refused",
        arguments: [
            JSONValue.number(0), .number(-3), .string("0%"),
            .string("-5%"), .string("half"), .bool(true),
        ]
    )
    func refusedSizes(_ value: JSONValue) {
        let core = makeTestCore()
        let answer = core.execute(
            "space_overview.set_space_size",
            args: [value]
        )
        #expect(!answer.isSuccess)
        #expect(core.appWide.spaceOverviewSize == .byDefault)
    }

    @Test("a share follows the screen, points stop at its height")
    func height() {
        #expect(SpaceOverviewSize.share(0.5).height(on: 900) == 450)
        #expect(SpaceOverviewSize.points(300).height(on: 900) == 300)
        #expect(SpaceOverviewSize.points(1200).height(on: 900) == 900)
    }

    // MARK: - The verbs

    @Test("show raises the GUI's hook, once per call")
    func show() {
        let core = makeTestCore()
        var shows = 0
        core.uiBridge.onSpaceOverviewShow = { shows += 1 }
        #expect(core.execute("space_overview.show").isSuccess)
        #expect(shows == 1)
    }

    @Test("names and screens take their own values alone")
    func setters() {
        let core = makeTestCore()
        let names = "space_overview.set_show_names"
        let screens = "space_overview.set_screens"
        #expect(core.execute(names, args: [.bool(false)]).isSuccess)
        #expect(!core.appWide.spaceOverviewShowNames)
        #expect(!core.execute(names, args: [.string("some")]).isSuccess)
        #expect(core.execute(screens, args: [.string("pointer")]).isSuccess)
        #expect(core.appWide.spaceOverviewScreens == .pointer)
        #expect(!core.execute(screens, args: [.string("main")]).isSuccess)
        #expect(core.appWide.spaceOverviewScreens == .pointer)
    }

    // MARK: - gui.json

    private func root(_ value: AppWideSettings) throws -> [String: Any] {
        var config = GuiConfig()
        config.appWide = value
        return try #require(
            JSONSerialization.jsonObject(
                with: JSONEncoder().encode(config)
            ) as? [String: Any]
        )
    }

    private func decoded(_ root: [String: Any]) throws -> AppWideSettings {
        let config = try JSONDecoder().decode(
            GuiConfig.self,
            from: JSONSerialization.data(withJSONObject: root)
        )
        return try #require(config.appWide)
    }

    @Test(
        "the group round-trips under its stored names",
        arguments: [SpaceOverviewSize.share(0.65), .points(420)]
    )
    func roundTrip(_ size: SpaceOverviewSize) throws {
        var value = AppWideSettings()
        value.spaceOverviewSize = size
        value.spaceOverviewShowNames = false
        value.spaceOverviewScreens = .pointer
        let root = try root(value)
        let group = try #require(root["space_overview"] as? [String: Any])
        #expect(Set(group.keys) == ["space_size", "show_names", "screens"])
        #expect(try decoded(root) == value)
    }

    @Test("a file from before the group reads the defaults")
    func absent() throws {
        var value = AppWideSettings()
        value.spaceOverviewShowNames = false
        var root = try root(value)
        root["space_overview"] = nil
        #expect(try decoded(root) == AppWideSettings())
    }

    @Test("a value no setter takes fails the file")
    func strict() throws {
        for size in [0, "half"] as [Any] {
            var root = try root(AppWideSettings())
            root["space_overview"] = ["space_size": size]
            #expect(throws: DecodingError.self) { try decoded(root) }
        }
    }

    @Test("a Lua-owned reload reads the values init.lua sets now")
    func luaReload() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("space-overview-\(UUID().uuidString)")
        )
        let write = { (lua: String) in
            try FileManager.default.createDirectory(
                at: core.configURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try lua.write(
                to: core.configURL,
                atomically: true,
                encoding: .utf8
            )
            core.loadConfig()
        }
        try write(
            """
            space_overview.set_space_size("70%")
            space_overview.set_show_names(false)
            space_overview.set_screens("pointer")
            """
        )
        #expect(!core.isGuiManaged)
        #expect(core.appWide.spaceOverviewSize == .share(0.7))
        #expect(!core.appWide.spaceOverviewShowNames)
        #expect(core.appWide.spaceOverviewScreens == .pointer)
        try write("-- nothing\n")
        #expect(core.appWide.spaceOverview == AppWideSettings().spaceOverview)
    }
}
