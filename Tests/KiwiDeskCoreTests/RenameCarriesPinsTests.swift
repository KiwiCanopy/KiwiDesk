import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Settings rename of a Space keeps its pins at the screen counts
/// the draft does not show (#3644): the draft holds one count's
/// pins, so the Save takes the rename (old id → new id) and moves
/// every count's pins ahead of `unpinUnlisted`.
@Suite("A rename carries its pins at every count (#3644)", .serialized)
@MainActor
struct RenameCarriesPinsTests {
    private let laptop = Display(
        id: DisplayID(1),
        name: "LAPTOP",
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
    )
    private let a = SpaceID("A")
    private let b = SpaceID("B")
    private let renamed = SpaceID("Mail")

    private func key(_ raw: String) -> ScreenSlotKey {
        ScreenSlotKey(parsing: raw)!
    }

    @Test("renaming applies at once, so a swap holds")
    func swapHolds() {
        let pins = ScreenPins([a: key("2/1"), b: key("2/2")])
        let swapped = pins.renaming([a: b, b: a])
        #expect(swapped.view(count: 2) == [b: key("2/1"), a: key("2/2")])
    }

    /// "Desk" knows one screen and two, Space A pinned at both; the
    /// laptop alone is connected, and the stored-profile draft renames
    /// A, carrying only its one-screen pin.
    @Test("a stored-profile Save carries the other count's pin")
    func storedSaveCarries() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3644-ren-\(UUID().uuidString)")
        )
        core.handle(.displaysChanged([laptop]))
        var desk = Profile(
            name: "Desk",
            monitorSets: [
                MonitorSet(monitors: [laptop.fingerprint]),
                MonitorSet(monitors: ["LG:2560x1440", laptop.fingerprint]),
            ],
            spaces: [a, b],
            spaceModes: [:],
            settings: TilingSettings()
        )
        desk.replacePins(with: ScreenPins([a: key("1/1"), b: key("2/2")]))
        desk.pin(a, to: key("2/1"))
        try core.profiles.write(desk)
        var config = try core.loadGuiConfig(editing: "Desk")
        let didRename = config.renameSpace(from: a, to: renamed)
        #expect(didRename)
        try core.overwriteProfile(
            named: "Desk",
            with: config,
            writingRules: true,
            renamedSpaces: [a: renamed]
        )
        let saved = try core.profiles.read(name: "Desk")
        #expect(saved.spaceMonitorMap.view(count: 2)[renamed] == key("2/1"))
        #expect(saved.spaceMonitorMap.view(count: 2)[a] == nil)
        #expect(saved.spaceMonitorMap.view(count: 1)[renamed] == key("1/1"))
        #expect(saved.spaceMonitorMap.view(count: 2)[b] == key("2/2"))
    }

    /// The live Save: the draft's rename applied live, then
    /// `persistProfile` with the log.
    @Test("a live Save carries the other count's pin")
    func liveSaveCarries() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3644-rnl-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([laptop]))
        var desk = Profile(
            name: "Desk",
            monitorSets: [
                MonitorSet(monitors: [laptop.fingerprint]),
                MonitorSet(monitors: ["LG:2560x1440", laptop.fingerprint]),
            ],
            spaces: [a, b],
            spaceModes: [:],
            settings: TilingSettings()
        )
        desk.replacePins(with: ScreenPins([a: key("1/1")]))
        desk.pin(a, to: key("2/1"))
        try core.profiles.write(desk)
        try core.loadProfile(named: "Desk")
        var config = core.loadGuiConfig()
        let didRename = config.renameSpace(from: a, to: renamed)
        #expect(didRename)
        core.applyProfileScopedState(from: config, applyingModesFor: [])
        _ = try core.persistProfile(
            named: "Desk",
            modes: nil,
            renamedSpaces: [a: renamed]
        )
        let saved = try core.profiles.read(name: "Desk")
        #expect(saved.spaceMonitorMap.view(count: 2)[renamed] == key("2/1"))
        #expect(saved.spaceMonitorMap.view(count: 2)[a] == nil)
    }
}
