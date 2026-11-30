import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Counts profile writes for a test that must see none.
@MainActor
private final class WriteCount {
    var count = 0
}

/// A count's default and its last used are this Mac's, in
/// `machine.json`, and only a deliberate act writes either (#3648 ▸
/// per-Mac default ruling and the 2026-11-27 Save ruling).
@Suite("Per-Mac default and last used (#3648)", .serialized)
@MainActor
struct PerMacDefaultTests {
    private func makeCore(_ dir: URL? = nil) -> KiwiCore {
        makeTestCore(
            configDirectory: dir
                ?? testTemporaryDirectory
                .appendingPathComponent("kiwi-3648-\(UUID().uuidString)")
        )
    }

    private func connect(_ core: KiwiCore, _ names: [String]) {
        core.handle(
            .displaysChanged(
                names.enumerated().map { index, name in
                    Display(
                        id: DisplayID(UInt32(index + 1)),
                        name: name,
                        frame: CGRect(
                            x: CGFloat(index) * 100,
                            y: 0,
                            width: 100,
                            height: 100
                        )
                    )
                }
            )
        )
    }

    private func last(_ core: KiwiCore, _ count: Int = 1) -> String? {
        core.profiles.lastProfile(count: count)?.name
    }

    @Test("set_default_profile writes this Mac's file, never a profile")
    func defaultIsPerMac() throws {
        let core = makeCore()
        connect(core, ["A"])
        try core.persistProfile(named: "Work", modes: nil)
        let writes = WriteCount()
        let wired = core.profiles.onProfileWritten
        core.profiles.onProfileWritten = {
            writes.count += 1
            wired()
        }
        #expect(
            core.execute("set_default_profile", args: [.string("Work")])
                .isSuccess
        )
        #expect(writes.count == 0)
        let work = try core.profiles.read(name: "Work")
        #expect(core.profiles.machineFile().defaultProfiles == [1: work.id])
        // A second Mac on the same profile folder keeps its own.
        let other = makeTestCore(configDirectory: core.configDirectory)
        other.profiles.machine = MachineConfigStore(
            directory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3648-mac2-\(UUID())")
        )
        #expect(other.profiles.defaultProfile(count: 1) == nil)
    }

    @Test("a gui.json save keeps the two maps")
    func guiSaveKeepsTheMaps() throws {
        let core = makeCore()
        connect(core, ["A"])
        try core.persistProfile(named: "Work", modes: nil)
        try core.profiles.setDefault(name: "Work", count: 1)
        try core.guiConfigStore.save(GuiConfig())
        #expect(core.profiles.defaultProfile(count: 1)?.name == "Work")
        #expect(last(core) == "Work")
    }

    @Test("an explicit load and a page pick record last used")
    func deliberateActsRecord() throws {
        let core = makeCore()
        connect(core, ["A"])
        try core.persistProfile(named: "Work", modes: nil)
        try core.persistProfile(named: "Home", modes: nil)
        #expect(last(core) == "Home")
        try core.loadProfile(named: "Work")
        #expect(last(core) == "Work")
        try core.claimMonitorSet(core.liveFingerprints, for: "Home")
        #expect(last(core) == "Home")
    }

    /// Pinned so nobody adds it later (owner, 2026-11-27): a Save of
    /// an existing profile, a copy, an apply and a screen-change
    /// match never record.
    @Test("a Save, a copy, an apply and a match never record")
    func otherWritesNeverRecord() throws {
        let core = makeCore()
        connect(core, ["A"])
        try core.persistProfile(named: "Work", modes: nil)
        connect(core, ["B"])
        try core.persistProfile(named: "Home", modes: nil)
        #expect(last(core) == "Home")
        connect(core, ["A"])
        #expect(core.profiles.currentName == "Work")
        try core.persistProfile(named: "Work", modes: nil)
        #expect(last(core) == "Home")
        _ = try core.copyProfile(
            named: "Work",
            to: "Copy",
            with: core.loadGuiConfig()
        )
        core.apply(
            profile: try core.profiles.read(name: "Work"),
            cause: .explicit
        )
        #expect(last(core) == "Home")
    }

    @Test("a delete drops its id from both maps, with no heir")
    func deleteForgets() throws {
        let core = makeCore()
        connect(core, ["A"])
        try core.persistProfile(named: "Work", modes: nil)
        try core.persistProfile(named: "Home", modes: nil)
        try core.profiles.setDefault(name: "Home", count: 1)
        try core.profiles.delete(name: "Home")
        #expect(core.profiles.defaultProfile(count: 1) == nil)
        #expect(last(core) == nil)
        #expect(core.profiles.machineFile().lastProfiles.isEmpty)
        #expect(core.profiles.machineFile().defaultProfiles.isEmpty)
    }

    /// The default loads silently where no profile holds the
    /// screens, and takes them in its live order, so its pins stick.
    @Test("a default load stores the setup under the default")
    func defaultLoadStoresTheSetup() throws {
        let core = makeCore()
        connect(core, ["A", "B"])
        try core.persistProfile(named: "Work", modes: nil)
        connect(core, ["P", "Q"])
        try core.persistProfile(named: "Spare", modes: nil)
        try core.profiles.setDefault(name: "Work", count: 2)
        connect(core, ["C"])
        connect(core, ["X", "Y"])
        #expect(core.profiles.currentName == "Work")
        let work = try core.profiles.read(name: "Work")
        #expect(work.set(matching: core.liveFingerprints) != nil)
        #expect(!core.profiles.isDirty)
        // Last used stays Spare's Save as New: a default load is no
        // deliberate act.
        #expect(last(core, 2) == "Spare")
    }

    /// A machine event: it writes no profile while a synced change
    /// is being adopted (#2324 slice 3, `SyncWriterCensusTests`).
    @Test("the default's setup write stands down inside the sync door")
    func setupWriteStandsDown() throws {
        let core = makeCore()
        connect(core, ["A", "B"])
        try core.persistProfile(named: "Work", modes: nil)
        connect(core, ["X", "Y"])
        let file = try core.profiles.fileURL(name: "Work")
        let before = try Data(contentsOf: file)
        core.sync.adopting = 1
        core.storeDefaultSetup("Work")
        #expect(try Data(contentsOf: file) == before)
        core.sync.adopting = 0
        core.storeDefaultSetup("Work")
        #expect(try Data(contentsOf: file) != before)
    }

    /// The same count, other screens: the live default is the
    /// current profile, and it takes them too (the no-apply arm).
    @Test("a same-count swap stores the setup under the live default")
    func sameCountSwapStores() throws {
        let core = makeCore()
        connect(core, ["A", "B"])
        try core.persistProfile(named: "Work", modes: nil)
        try core.profiles.setDefault(name: "Work", count: 2)
        connect(core, ["X", "Y"])
        #expect(core.profiles.currentName == "Work")
        let work = try core.profiles.read(name: "Work")
        #expect(work.set(matching: ["X:100x100", "Y:100x100"]) != nil)
        #expect(work.set(matching: ["A:100x100", "B:100x100"]) != nil)
    }

    /// A re-choice after an edit or a delete is no screen report.
    @Test("a re-choice with no screen report stores nothing")
    func reChoiceStoresNothing() throws {
        let core = makeCore()
        connect(core, ["A", "B"])
        try core.persistProfile(named: "Work", modes: nil)
        connect(core, ["X", "Y"])
        try core.profiles.setDefault(name: "Work", count: 2)
        core.handleMonitorChange()
        let work = try core.profiles.read(name: "Work")
        #expect(work.set(matching: core.liveFingerprints) == nil)
    }

    /// Last used with this many screens: a load on screens of
    /// another count records nothing.
    @Test("a load on another count records nothing")
    func otherCountLoadRecordsNothing() throws {
        let core = makeCore()
        connect(core, ["A", "B"])
        try core.persistProfile(named: "Pair", modes: nil)
        connect(core, ["X", "Y"])
        try core.persistProfile(named: "Other", modes: nil)
        connect(core, ["C"])
        try core.persistProfile(named: "Solo", modes: nil)
        try core.loadProfile(named: "Pair")
        #expect(last(core, 2) == "Other")
        #expect(last(core, 1) == "Solo")
    }

    /// A default outlives its arrangement (#3644 ▸ previews ruling
    /// 6): a map entry naming a profile of another count still
    /// answers, and matches as that count's default.
    @Test("a default for a count its profile does not know answers")
    func defaultForAnUnknownCountAnswers() throws {
        let core = makeCore()
        connect(core, ["A"])
        try core.persistProfile(named: "Solo", modes: nil)
        let solo = try core.profiles.read(name: "Solo")
        try core.profiles.updateMachine { $0.defaultProfiles = [2: solo.id] }
        #expect(core.profiles.defaultProfile(count: 2)?.name == "Solo")
        #expect(
            core.profiles.match(fingerprints: ["X:1x1", "Y:1x1"])
                == .countDefault(solo)
        )
    }
}
