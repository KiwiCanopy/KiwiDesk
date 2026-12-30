import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// `tiling.set_start` lasts the session: the page follows it, but
/// its checklist and other profiles keep the stored value (#4381).
@Suite("A session start value is no reach (#4381)", .serialized)
@MainActor
struct ReachSessionStartTests {
    /// Work loaded with its own start value, Home following On.
    private func model(own: Bool?) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        var work = profile("Work")
        work.settings.tiling.start = own
        try core.profiles.save(work)
        try core.profiles.write(profile("Home"))
        core.tiler.settings.tiling = work.settings.tiling
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func profile(_ name: String) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1")],
            spaceModes: [:],
            settings: TilingSettings()
        )
    }

    private func setStart(_ on: Bool, in model: SettingsModel) {
        #expect(
            model.core.execute("tiling.set_start", args: [.bool(on)])
                .isSuccess
        )
        model.liveSettingsMoved()
        // Vacuity: the page did follow live.
        #expect(model.tilingStartOn == on)
    }

    @Test("a clean draft stays clean")
    func cleanDraftStaysClean() throws {
        let model = try model(own: nil)
        setStart(false, in: model)
        #expect(model.reachDiffRows().isEmpty)
        #expect(!model.isDirty)
    }

    @Test("a tick hands on the stored value, which the checklist names")
    func tickHandsOnTheStoredValue() throws {
        let model = try model(own: false)
        setStart(true, in: model)
        #expect(!model.tilingStartReached)
        model.setProfile(
            .tilingStart,
            RuleReachTable<Bool>.tilingStartKey,
            "Home",
            true
        )
        #expect(model.isDirty)
        let rows = model.reachDiffRows()
        #expect(rows.count == 1)
        #expect(rows.first?.newValue == "Off")
    }

    @Test("an edited start value is what the checklist names")
    func editIsReached() throws {
        let model = try model(own: false)
        #expect(!model.tilingStartReached)
        model.config.settings.tiling.start = true
        #expect(model.tilingStartReached)
    }

    @Test("a start value kept under a dirty draft is what a tick hands on")
    func keptValueIsReached() throws {
        let model = try model(own: false)
        // The app delegate's wiring, which a test model lacks.
        model.core.onLiveProfileWritten = { [weak model] edit, persisted in
            model?.adoptLiveWrite(edit, persisted: persisted)
        }
        setStart(true, in: model)
        model.config.settings.resizeStep += 10
        model.refreshUnsavedLive()
        let ids = SettingsDiffRowSource.rows(for: model)
            .filter { $0.section == .live }.flatMap(\.keepIDs)
        #expect(model.keepLive(ids)?.refused.isEmpty == true)
        let work = try model.core.profiles.read(name: "Work")
        #expect(work.settings.tiling.start == true)
        // Vacuity: a clean draft would have re-read whole.
        #expect(model.isDirty)
        #expect(model.tilingStartReached)
    }

    @Test("the start row's checklist reads the reached value")
    func checklistReadsTheReachedValue() throws {
        let source = try SourceScan.blankedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/Keybindings/"
                        + "TilingOffRows.swift"
                )
        ).split(whereSeparator: \.isWhitespace).joined()
        #expect(
            source.contains(
                "reading:model.tilingStartReach(),"
                    + "on:model.tilingStartReached)"
            )
        )
        #expect(
            source.contains(
                "reading:model.tilingOffHidesReach(key),"
                    + "on:model.tilingOffHidesReached(key))"
            )
        )
    }

    @Test(
        "saving an edit back over a session value lands the edit (#4398)",
        arguments: [nil, true]
    )
    func editBackIsSaved(own: Bool?) throws {
        let model = try model(own: own)
        setStart(false, in: model)
        model.config.settings.tiling.start = true
        #expect(model.isDirty)
        model.updateActiveProfile()
        let core = model.core
        let work = try core.profiles.read(name: "Work")
        #expect(work.settings.tiling.start == own)
        #expect(core.tiler.settings.tiling.start == own)
        #expect(core.state.tilingStart.startsTiled(SpaceID("1")))
        #expect(model.tilingStartOn)
        #expect(!model.isDirty)
    }

    @Test("an All profiles edit over a session value lands live (#4398)")
    func sharedEditIsSaved() throws {
        let model = try model(own: nil)
        let core = model.core
        core.setAppWide(persisting: true) { $0.tilingStartGlobal = false }
        model.reload()
        setStart(false, in: model)
        model.config.settings.tiling.start = true
        model.updateActiveProfile()
        #expect(core.appWideSettled.tilingStartGlobal)
        let work = try core.profiles.read(name: "Work")
        #expect(work.settings.tiling.start == nil)
        #expect(core.state.tilingStart.startsTiled(SpaceID("1")))
        #expect(model.tilingStartOn)
    }

    @Test("a saved tick leaves both profiles on the value it named (#4398)")
    func savedTickMatches() throws {
        let model = try model(own: false)
        setStart(true, in: model)
        model.refreshUnsavedLive()
        // Vacuity: the live row was there to leave out.
        #expect(startLiveRows(model).count == 1)
        model.setProfile(
            .tilingStart,
            RuleReachTable<Bool>.tilingStartKey,
            "Home",
            true
        )
        // The Save ends the session value, so no row says it keeps it.
        #expect(startLiveRows(model).isEmpty)
        model.updateActiveProfile()
        let core = model.core
        for name in ["Work", "Home"] {
            let stored = try core.profiles.read(name: name)
            #expect(stored.settings.tiling.start == false)
        }
        #expect(core.tiler.settings.tiling.start == false)
        #expect(!model.isDirty)
    }

    @Test("a value the tables rewrite stays live's until they do (#4398)")
    func rewrittenValueWaits() throws {
        let model = try model(own: false)
        model.setAllProfiles(
            .tilingStart,
            RuleReachTable<Bool>.tilingStartKey,
            true
        )
        // Vacuity: the pick drops Work's own value.
        let work = model.encodedReach?.tilingStart.tilingOwn(
            RuleReachTable<Bool>.tilingStartKey,
            for: "Work"
        )
        #expect(work == nil)
        // A nil here would follow the shared On until it moves.
        let tiling = model.config.settings.tiling
        #expect(model.keepingLiveTilingToggle(tiling).start == false)
        model.updateActiveProfile()
        let core = model.core
        #expect(!core.appWideSettled.tilingStartGlobal)
        #expect(core.tiler.settings.tiling.start == nil)
        #expect(!core.state.tilingStart.startsTiled(SpaceID("1")))
    }

    @Test("a tick taken back leaves the session value to a Save (#4398)")
    func tickTakenBackKeepsTheSession() throws {
        let model = try model(own: false)
        setStart(true, in: model)
        model.refreshUnsavedLive()
        for on in [true, false] {
            model.setProfile(
                .tilingStart,
                RuleReachTable<Bool>.tilingStartKey,
                "Home",
                on
            )
        }
        #expect(startLiveRows(model).count == 1)
        model.config.settings.resizeStep += 10
        model.updateActiveProfile()
        #expect(model.core.tiler.settings.tiling.start == true)
    }

    @Test("unticking All profiles on an equal own value is no edit (#4398)")
    func equalOwnValueStays() throws {
        let model = try model(own: true)
        setStart(false, in: model)
        model.refreshUnsavedLive()
        model.setAllProfiles(
            .tilingStart,
            RuleReachTable<Bool>.tilingStartKey,
            false
        )
        // Vacuity: the untick was recorded.
        #expect(!model.reachEdits.isEmpty)
        #expect(!model.isDirty)
        #expect(startLiveRows(model).count == 1)
        model.config.settings.resizeStep += 10
        model.updateActiveProfile()
        // As any unrelated Save, it keeps the session value.
        #expect(model.core.tiler.settings.tiling.start == false)
    }

    private func startLiveRows(_ model: SettingsModel) -> [SettingsDiffRow] {
        SettingsDiffRowSource.rows(for: model).filter {
            $0.section == .live && $0.key == .behaviour(.tilingStart)
        }
    }
}
