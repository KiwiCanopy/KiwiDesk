import Foundation
import Testing

@testable import KiwiDeskCore

/// `look_change` (#3924): one event per settled change of the paint,
/// by whichever door, carrying what `look.current` answers.
@Suite("look_change event (#3924)", .serialized)
@MainActor
struct LookChangeEventTests {
    @MainActor
    private final class Heard {
        var events: [[String: JSONValue]] = []
    }

    /// A core whose launch look is already announced.
    private func settledCore() async throws -> (KiwiCore, Heard) {
        let core = try KeepFixture.core()
        core.scheduleLookSettle()
        await settle(core)
        return (core, listen(core))
    }

    private func listen(_ core: KiwiCore) -> Heard {
        let heard = Heard()
        core.bus.addSink { event, data in
            guard event == .lookChange, case .object(let fields) = data
            else { return }
            heard.events.append(fields)
        }
        return heard
    }

    private func settle(_ core: KiwiCore) async {
        await core.deferred.task(for: .lookSettle)?.value
    }

    private func set(_ core: KiwiCore, _ command: String, _ value: String) {
        #expect(core.execute(command, args: [.string(value)]).isSuccess)
    }

    private func color(
        _ event: [String: JSONValue]?,
        _ path: String
    ) -> JSONValue? {
        guard case .object(let colors)? = event?["colors"] else { return nil }
        return colors[path]
    }

    private func otherBundled(_ core: KiwiCore) throws -> ShelfLook {
        let worn = core.wornLibraryLook?.name
        return try #require(core.bundledLooks.first { $0.name != worn })
    }

    @Test("a burst of setters is one event with the final values")
    func burstIsOneEvent() async throws {
        let (core, heard) = try await settledCore()
        set(core, "border.set_focused_color", "#111111")
        set(core, "kiwishelf.set_fill_color", "#222222")
        set(core, "border.set_focused_color", "#333333")
        await settle(core)
        #expect(heard.events.count == 1)
        let event = heard.events.first
        #expect(color(event, "border.focused_color") == .string("#333333"))
        #expect(color(event, "kiwishelf.fill_color") == .string("#222222"))
    }

    @Test("the same paint is silent: respelled, undone, or no look value")
    func unchangedIsSilent() async throws {
        let (core, heard) = try await settledCore()
        set(core, "border.set_focused_color", "#8db354")
        await settle(core)
        #expect(heard.events.count == 1)
        set(core, "border.set_focused_color", "#8DB354FF")
        await settle(core)
        set(core, "border.set_focused_color", "#111111")
        set(core, "border.set_focused_color", "#8db354")
        await settle(core)
        core.tiler.settings.mouse.hoverFocus.toggle()
        await settle(core)
        #expect(heard.events.count == 1)
    }

    @Test("look.apply names the look; a recolour keeps the name")
    func matchStates() async throws {
        let (core, heard) = try await settledCore()
        let look = try otherBundled(core)
        set(core, "look.apply", look.name)
        await settle(core)
        #expect(heard.events.last?["name"] == .string(look.name))
        #expect(heard.events.last?["worn"] == .string("applied"))
        set(core, "border.set_focused_color", "#123456")
        await settle(core)
        #expect(heard.events.last?["name"] == .string(look.name))
        #expect(heard.events.last?["worn"] == .string("other_colors"))
        core.tiler.settings.borderStyle.width += 1.5
        await settle(core)
        #expect(heard.events.last?["name"] == .null)
        #expect(heard.events.last?["worn"] == .null)
        #expect(heard.events.count == 3)
    }

    /// The saved look shares the bundled one's shape and comes after
    /// it, so a first-match lookup would name the bundled one.
    @Test("an exact match beats an earlier one in other colours")
    func appliedWins() async throws {
        let (core, heard) = try await settledCore()
        set(core, "look.apply", try otherBundled(core).name)
        set(core, "border.set_focused_color", "#123456")
        set(core, "look.save", "Mine")
        await settle(core)
        #expect(heard.events.last?["name"] == .string("Mine"))
        #expect(heard.events.last?["worn"] == .string("applied"))
    }

    @Test("the look holding the worn wallpaper is the one named")
    func wallpaperBreaksTheTie() throws {
        let core = makeTestCore()
        let bundled = try otherBundled(core)
        set(core, "look.apply", bundled.name)
        set(core, "look.save", "Pictured")
        let picture = LookWallpaper.all(
            String(repeating: "a", count: 64) + ".png"
        )
        try core.setLookWallpaper(picture, of: "Pictured")
        core.tiler.settings.lookWallpaper = picture
        #expect(core.wornLibraryLook?.name == "Pictured")
        core.tiler.settings.lookWallpaper = nil
        #expect(core.wornLibraryLook?.name == bundled.name)
    }

    /// A settle before the start, as a reset makes, must not use up
    /// the launch event. The start stops at its latch, short of the
    /// machine.
    @Test("a start announces a look already announced while idle")
    func startAnnouncesAgain() async throws {
        let core = makeTestCore()
        core.scheduleLookSettle()
        await settle(core)
        let heard = listen(core)
        core.boot.admitsStart = { false }
        core.start()
        core.boot.publish(.scanning(scanned: 1, total: 9))
        core.boot.publish(.ready)
        core.scheduleLookSettle()
        await settle(core)
        #expect(heard.events.count == 1)
    }

    @Test("a recoloured look keeps its name over its shape's twin")
    func wallpaperBreaksTheRecolouredTie() throws {
        let core = makeTestCore()
        set(core, "look.apply", try otherBundled(core).name)
        set(core, "look.save", "Pictured")
        let picture = LookWallpaper.all(
            String(repeating: "a", count: 64) + ".png"
        )
        try core.setLookWallpaper(picture, of: "Pictured")
        core.tiler.settings.lookWallpaper = picture
        set(core, "border.set_focused_color", "#123456")
        let worn = try #require(core.wornLibraryMatch)
        #expect(worn.look.name == "Pictured")
        #expect(worn.match == .otherColors)
        #expect(core.wornLibraryLook == nil)
    }

    /// The profile loads only when the scan ends, so a settle that
    /// fires mid-scan would announce the look before it.
    @Test("a boot still scanning announces nothing")
    func bootHoldsTheSettle() async throws {
        let core = makeTestCore()
        core.announcedLook = nil
        let heard = listen(core)
        core.boot.publish(.scanning(scanned: 1, total: 9))
        core.scheduleLookSettle()
        await settle(core)
        #expect(heard.events.isEmpty)
        core.tiler.settings.borderStyle.focusedColor = "#ABCDEF"
        core.boot.publish(.ready)
        core.scheduleLookSettle()
        await settle(core)
        #expect(heard.events.count == 1)
        #expect(
            color(heard.events.first, "border.focused_color")
                == .string("#ABCDEF")
        )
    }

    @Test("a profile load announces its own look")
    func profileLoad() async throws {
        let (core, heard) = try await settledCore()
        var other = KeepFixture.profile("Other")
        other.settings.borderStyle.focusedColor = "#ABCDEF"
        try core.profiles.save(other)
        KeepFixture.load("Other", core)
        await settle(core)
        #expect(heard.events.count == 1)
        #expect(
            color(heard.events.last, "border.focused_color")
                == .string("#ABCDEF")
        )
    }

    @Test("the tour's paint announces itself")
    func tourPaint() async throws {
        let (core, heard) = try await settledCore()
        let look = try otherBundled(core)
        core.paintShelf(look: look, palette: nil)
        await settle(core)
        #expect(heard.events.map { $0["name"] } == [.string(look.name)])
    }

    /// A launch that writes no setting is announced by `loadConfig`'s
    /// own line alone, so the settings hook is cut here.
    @Test("a launch announces once, an unchanged reload nothing")
    func launchAndReload() async throws {
        let core = makeTestCore()
        core.tiler.onSettingsMoved = nil
        core.deferred.cancel(.lookSettle)
        core.announcedLook = nil
        let heard = listen(core)
        core.loadConfig()
        await settle(core)
        #expect(heard.events.count == 1)
        core.loadConfig()
        await settle(core)
        #expect(heard.events.count == 1)
    }

    @Test("the event carries what look.current answers")
    func matchesLookCurrent() async throws {
        let (core, heard) = try await settledCore()
        set(core, "look.apply", try otherBundled(core).name)
        await settle(core)
        guard case .object(let current)? = core.execute("look.current").data
        else {
            Issue.record("look.current answered no object")
            return
        }
        let event = try #require(heard.events.last)
        #expect(Set(event.keys) == ["name", "worn", "style", "colors"])
        for (key, value) in event {
            #expect(current[key] == value, "\(key)")
        }
    }

    @Test("Lua hears name, worn, colors and style, nil for no match")
    func luaArguments() async throws {
        let core = makeTestCore()
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        try """
        KiwiDesk.on("look_change", function(name, worn, colors, style)
            seen = tostring(name) .. ">" .. tostring(worn) .. ">"
                .. colors["border.focused_color"] .. ">"
                .. tostring(style["border.width"])
        end)
        """
        .write(to: core.configURL, atomically: true, encoding: .utf8)
        core.loadConfig()
        let look = try otherBundled(core)
        set(core, "look.apply", look.name)
        core.tiler.settings.borderStyle.focusedColor = "#123456"
        await settle(core)
        guard case .string(let named)? = core.lua?.global("seen") else {
            Issue.record("the callback did not run")
            return
        }
        #expect(named.hasPrefix("\(look.name)>other_colors>#123456>"))
        core.tiler.settings.borderStyle.width += 1.5
        await settle(core)
        guard case .string(let unnamed)? = core.lua?.global("seen") else {
            Issue.record("the callback did not run")
            return
        }
        #expect(unnamed.hasPrefix("nil>nil>#123456>"))
        #expect(!unnamed.hasSuffix(">nil"))
    }
}
