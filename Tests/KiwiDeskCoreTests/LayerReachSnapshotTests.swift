import Foundation
import Testing

@testable import KiwiDeskCore

/// #2022: layer edits are laid over the stored shortcut files
/// ahead of the key table (`rewriteLayers`), and a save writes
/// every file whose layers moved — and only those.
@Suite("Rule reach, layer edits (#2022)")
@MainActor
struct LayerReachSnapshotTests {
    private func row(_ combo: String, _ lua: String) -> KeyBinding {
        KeyBinding(combo: combo, lua: lua, kind: .custom, label: lua)
    }

    private var gaming: KeyLayer {
        KeyLayer(name: "Gaming", bindings: [row("w", "up()")])
    }

    private var base: [KeyLayer] {
        [
            KeyLayer(name: "default", bindings: [row("alt+g", "go()")]),
            gaming,
        ]
    }

    private func dropping(_ name: String) -> ([KeyLayer]) -> [KeyLayer] {
        { $0.filter { $0.name != name } }
    }

    private func makeCore() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-layer-\(UUID().uuidString)")
        )
        var gui = GuiConfig()
        gui.layers = base
        try core.guiConfigStore.save(gui)
        for name in ["Desk", "Laptop", "Travel"] {
            try core.profiles.save(
                Profile(
                    name: name,
                    monitorSets: [MonitorSet(monitors: ["\(name):1x1"])],
                    spaceModes: [:],
                    settings: TilingSettings()
                )
            )
        }
        return core
    }

    private func bytes(_ core: KiwiCore, _ name: String) throws -> Data {
        try Data(contentsOf: core.profiles.fileURL(name: name))
    }

    @Test("leaving one profile out marks it and keeps the base")
    func leaveOneOut() throws {
        let core = try makeCore()
        let laptop = try bytes(core, "Laptop")
        var snapshot = try #require(core.ruleReachSnapshot())
        try snapshot.rewriteLayers(["Desk": dropping("Gaming")])
        #expect(snapshot.isEdited)
        #expect(snapshot.layerTable.leftOut("Gaming") == ["Desk"])
        try core.saveRuleReach(snapshot)
        #expect(
            try core.profiles.read(name: "Desk").layers?.leftOut
                == ["Gaming"]
        )
        #expect(
            core.guiConfigStore.load()?.layers.map(\.name)
                == ["default", "Gaming"]
        )
        #expect(try bytes(core, "Laptop") == laptop)
    }

    @Test("dropping a layer everywhere writes the base alone")
    func deleteEverywhere() throws {
        let core = try makeCore()
        let desk = try bytes(core, "Desk")
        var snapshot = try #require(core.ruleReachSnapshot())
        let drop = dropping("Gaming")
        try snapshot.rewriteLayers(
            ["Desk": drop, "Laptop": drop, "Travel": drop],
            base: drop
        )
        try core.saveRuleReach(snapshot)
        #expect(
            core.guiConfigStore.load()?.layers.map(\.name)
                == ["default"]
        )
        // Nothing diverges, so no profile file is rewritten.
        #expect(try bytes(core, "Desk") == desk)
    }

    @Test("a layer leaving the base stays with the profiles that keep it")
    func sharedToListed() throws {
        let core = try makeCore()
        var snapshot = try #require(core.ruleReachSnapshot())
        try snapshot.rewriteLayers(
            ["Travel": dropping("Gaming")],
            base: dropping("Gaming")
        )
        try core.saveRuleReach(snapshot)
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.layers?.layers == [gaming])
        #expect(try core.profiles.read(name: "Travel").layers == nil)
        let table = try #require(core.ruleReachSnapshot()).layerTable
        #expect(
            table.reach(of: "Gaming", editing: "Desk")
                == .listed(["Desk", "Laptop"])
        )
    }

    @Test("an untouched snapshot is not edited")
    func untouchedIsClean() throws {
        let core = try makeCore()
        var snapshot = try #require(core.ruleReachSnapshot())
        try snapshot.rewriteLayers([:])
        #expect(!snapshot.isEdited)
    }

    @Test("a layer pass after a row encode is refused")
    func passAfterRowEncodeThrows() throws {
        let core = try makeCore()
        var snapshot = try #require(core.ruleReachSnapshot())
        snapshot.encodeKeys(try movedUp(snapshot))
        #expect(throws: LayerPassError.afterRowEncode) {
            try snapshot.rewriteLayers(["Desk": dropping("Gaming")])
        }
        #expect(throws: LayerPassError.afterRowEncode) {
            try snapshot.moveShortcutBase(
                onto: .hyper,
                liveSpaces: [],
                editing: nil,
                staying: { _, _ in false }
            )
        }
        // A row edit reaching one profile alone, base untouched.
        var listed = try #require(core.ruleReachSnapshot())
        var page = try movedUp(listed)
        for id in page.layers.flatMap(\.bindings).map(\.id) {
            page.picks[id] = .listed(["Desk"])
        }
        listed.encodeKeys(page)
        #expect(!listed.keyBaseMoved)
        #expect(throws: LayerPassError.afterRowEncode) {
            try listed.rewriteLayers(["Desk": dropping("Gaming")])
        }
    }

    @Test("dropping a base layer clears the marks naming it")
    func dropClearsMarks() throws {
        let core = try makeCore()
        var snapshot = try #require(core.ruleReachSnapshot())
        try snapshot.rewriteLayers(["Desk": dropping("Gaming")])
        try core.saveRuleReach(snapshot)
        var next = try #require(core.ruleReachSnapshot())
        // Only Laptop and Travel are reached; Desk's mark must go.
        let drop = dropping("Gaming")
        try next.rewriteLayers(["Laptop": drop, "Travel": drop], base: drop)
        try core.saveRuleReach(next)
        #expect(try core.profiles.read(name: "Desk").layers == nil)
    }

    /// Desk's page with Gaming's `up()` on another chord.
    private func movedUp(_ snapshot: RuleReachSnapshot) throws
        -> KeyPageDraft
    {
        let opened = snapshot.storedKeyLayers(for: "Desk")
        var page = KeyPageDraft(
            profile: "Desk",
            isLoaded: true,
            layers: opened,
            opened: opened,
            renames: .none
        )
        page.edit(try #require(page.id("up()", "w"))) { $0.combo = "s" }
        return page
    }

    /// The loaded page lacks a shared layer its profile leaves out;
    /// the base the page derives must keep it, in its place.
    @Test("the loaded page's base keeps a layer its profile left out")
    func pageBaseKeepsLeftOut() {
        var desk = KeyDesk(
            base: base,
            overrides: [("Desk", KeyLayerOverride(leftOut: ["Gaming"]))]
        )
        let page = desk.page("Desk")
        #expect(page.layers.map(\.name) == ["default"])
        let snapshot = desk.save(page)
        #expect(!snapshot.keyBaseMoved)
        #expect(desk.runs(nil) == ["alt+g go()", "w up()"])
    }
}
