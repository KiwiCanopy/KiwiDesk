import Foundation
import Testing

@testable import KiwiDeskCore

/// What a Space's row in the Desktop overview shows beside its ID:
/// the value, its stored form, the verb and the overview's reading
/// (#4460).
@Suite("KiwiHub's Space parts (#4460)")
@MainActor
struct KiwiHubSpacePartsTests {
    private let verb = "kiwihub.set_space_parts"

    @Test("the icon is on and the layout off by default")
    func defaults() {
        #expect(KiwiHubSpaceParts().shown == [.icon])
        #expect(KiwiHubSpaceParts(stored: []).shown.isEmpty)
    }

    @Test("back at the default nothing is stored")
    func sparse() {
        var value = KiwiHubSpaceParts()
        value.set([])
        #expect(value.stored == [])
        value.set([.icon, .layout])
        #expect(value.stored == ["layout", "icon"])
        value.set([.icon])
        #expect(value == KiwiHubSpaceParts())
    }

    @Test("a later release's name is skipped and kept")
    func unknownStays() {
        var value = KiwiHubSpaceParts(stored: ["later", "layout"])
        #expect(value.shown == [.layout])
        value.set([.icon])
        #expect(value.stored == ["icon", "later"])
        value.set([])
        #expect(value.stored == ["later"] && value.shown.isEmpty)
    }

    // MARK: - gui.json

    private func decoded(_ kiwihub: Any?) throws -> KiwiHubSpaceParts {
        var config = GuiConfig()
        config.appWide = AppWideSettings()
        var root = try #require(
            JSONSerialization.jsonObject(
                with: JSONEncoder().encode(config)
            ) as? [String: Any]
        )
        root["kiwihub"] = kiwihub
        let back = try JSONDecoder().decode(
            GuiConfig.self,
            from: JSONSerialization.data(withJSONObject: root)
        )
        return try #require(back.appWide).kiwiHubSpaceParts
    }

    private func group(
        of value: KiwiHubSpaceParts
    ) throws -> [String: Any]? {
        var config = GuiConfig()
        config.appWide = AppWideSettings()
        config.appWide?.kiwiHubSpaceParts = value
        let root = try #require(
            JSONSerialization.jsonObject(
                with: JSONEncoder().encode(config)
            ) as? [String: Any]
        )
        return root["kiwihub"] as? [String: Any]
    }

    /// Absent, empty and unknown-only are three values.
    @Test(
        "the stored list round-trips",
        arguments: [nil, [], ["later"], ["layout"], ["layout", "icon"]]
            as [[String]?]
    )
    func roundTrip(stored: [String]?) throws {
        let value = KiwiHubSpaceParts(stored: stored)
        let written = try group(of: value)
        #expect(written?["space_parts"] as? [String] == stored)
        #expect(try decoded(written) == value)
    }

    @Test("a value of the wrong type fails the file")
    func strict() {
        #expect(throws: DecodingError.self) {
            try decoded(["space_parts": "icon"])
        }
    }

    // MARK: - The verb

    @Test("set_space_parts takes a list, arguments or nothing")
    func setParts() {
        let core = makeTestCore()
        let shown = { core.appWide.kiwiHubSpaceParts.shown }
        let list = JSONValue.array([.string("icon"), .string("layout")])
        #expect(core.execute(verb, args: [list]).isSuccess)
        #expect(shown() == [.icon, .layout])
        #expect(core.execute(verb, args: [.string("layout")]).isSuccess)
        #expect(shown() == [.layout])
        #expect(core.execute(verb, args: [.array([])]).isSuccess)
        #expect(shown().isEmpty)
        #expect(core.execute(verb, args: [.string("icon")]).isSuccess)
        #expect(core.execute(verb, args: []).isSuccess)
        #expect(shown().isEmpty)
    }

    @Test("set_space_parts refuses an unknown part and a repeated one")
    func refusals() {
        let core = makeTestCore()
        let unknown = core.execute(
            verb,
            args: [.string("icon"), .string("name")]
        )
        #expect(
            unknown.error
                == CommandResponse.expected(KiwiHubSpacePart.self).error
        )
        let twice = core.execute(
            verb,
            args: [.string("icon"), .string("icon")]
        )
        #expect(twice.error == "expected each part once")
        #expect(core.appWide.kiwiHubSpaceParts == KiwiHubSpaceParts())
    }

    @Test("a Lua-owned reload reads the parts init.lua sets now")
    func luaReloadReadsTheFile() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwihub-parts-\(UUID().uuidString)")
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
        try write("kiwihub.set_space_parts({})\n")
        #expect(!core.isGuiManaged)
        #expect(core.appWide.kiwiHubSpaceParts.shown.isEmpty)
        try write("-- no parts\n")
        #expect(core.appWide.kiwiHubSpaceParts.shown == [.icon])
    }
}
