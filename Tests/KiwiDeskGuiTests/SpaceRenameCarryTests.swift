import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Settings rename is logged for the Save (#3644): the draft holds
/// one screen count's pins, so `SettingsModel.renameSpace` records
/// stored id → draft id and the Save hands Core what still holds.
/// Every Settings door that renames a Space takes it, never
/// `config.renameSpace` beside it, or that rename loses its pins at
/// the other counts on Save.
@MainActor
@Suite("A Settings rename carries its pins (#3644)", .tags(.census))
struct SpaceRenameCarryTests {
    private let a = SpaceID("A")
    private let b = SpaceID("B")

    private func model() -> SettingsModel {
        let model = makeTestModel()
        model.config.spaces = [a, b]
        model.cleanConfig = model.config
        return model
    }

    @Test("a rename is carried from the stored id")
    func renameIsCarried() {
        let model = model()
        #expect(model.renameSpace(from: a, to: SpaceID("Mail")))
        #expect(model.spaceRenamesToCarry == [a: SpaceID("Mail")])
    }

    @Test("a chain carries from the stored id to the last name")
    func chainCarries() {
        let model = model()
        model.renameSpace(from: a, to: SpaceID("Mail"))
        model.renameSpace(from: SpaceID("Mail"), to: SpaceID("Post"))
        #expect(model.spaceRenamesToCarry == [a: SpaceID("Post")])
    }

    @Test("a swap through a spare name carries both ways")
    func swapCarries() {
        let model = model()
        model.renameSpace(from: a, to: SpaceID("tmp"))
        model.renameSpace(from: b, to: a)
        model.renameSpace(from: SpaceID("tmp"), to: b)
        #expect(model.spaceRenamesToCarry == [a: b, b: a])
    }

    @Test("a Space added under the old name leaves the carry")
    func addUnderTheOldNameKeepsTheCarry() {
        let model = model()
        model.renameSpace(from: a, to: SpaceID("Mail"))
        model.config.spaces.append(a)
        #expect(model.spaceRenamesToCarry == [a: SpaceID("Mail")])
    }

    @Test("a rename of a Space the draft added carries nothing")
    func newSpaceCarriesNothing() {
        let model = model()
        model.config.spaces.append(SpaceID("X"))
        model.renameSpace(from: SpaceID("X"), to: SpaceID("Y"))
        #expect(model.spaceRenamesToCarry.isEmpty)
    }

    /// 2 → 3 is no rename, so 1 → 2 waits for a name that stays taken.
    @Test("a rename behind one onto a deleted Space's name carries nothing")
    func behindADeletedName() {
        let model = model()
        let c = SpaceID("deleted")
        model.config.spaces.append(c)
        model.cleanConfig = model.config
        model.config.removeSpace(c)
        #expect(model.renameSpace(from: b, to: c))
        #expect(model.renameSpace(from: a, to: b))
        #expect(model.replayedSpaces.isEmpty)
        #expect(model.spaceRenamesToCarry.isEmpty)
    }

    @Test("a renamed Space deleted after carries nothing")
    func deletedAfterCarriesNothing() {
        let model = model()
        model.renameSpace(from: a, to: SpaceID("Mail"))
        model.config.removeSpace(SpaceID("Mail"))
        #expect(model.spaceRenamesToCarry.isEmpty)
    }

    @Test("renaming back carries nothing")
    func renameBackCarriesNothing() {
        let model = model()
        model.renameSpace(from: a, to: SpaceID("Mail"))
        model.renameSpace(from: SpaceID("Mail"), to: a)
        #expect(model.spaceRenamesToCarry.isEmpty)
    }

    @Test("a deleted rename gives its name to the next one")
    func deletedRenameGivesItsName() {
        let model = model()
        model.renameSpace(from: a, to: SpaceID("Mail"))
        model.config.removeSpace(SpaceID("Mail"))
        model.renameSpace(from: b, to: SpaceID("Mail"))
        #expect(model.spaceRenamesToCarry == [b: SpaceID("Mail")])
    }

    @Test("a reload forgets the draft's log")
    func reloadForgets() {
        let model = model()
        model.renameSpace(from: a, to: SpaceID("Mail"))
        #expect(model.draftLog != DraftLog())
        model.reload()
        #expect(model.draftLog == DraftLog())
    }

    @Test("a refused rename logs nothing")
    func refusedLogsNothing() {
        let model = model()
        #expect(!model.renameSpace(from: a, to: b))
        #expect(model.draftLog.spaces.names.isEmpty)
    }

    @Test("config.renameSpace( is spelled only in the rename door")
    func oneRenameDoor() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        var hits: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let count = source.occurrences(of: "config.renameSpace(")
            guard count > 0 else { continue }
            hits[file.lastPathComponent] = count
        }
        #expect(hits == ["SettingsModel+SpaceRename.swift": 1])
    }

    @Test("both Save doors hand Core the renames")
    func saveDoorsHandTheRenames() throws {
        let settings = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
        for name in [
            "SettingsModel+Profiles.swift",
            "SettingsModel+ProfileOverrides.swift",
        ] {
            let source = SourceScan.stripComments(
                try String(
                    contentsOf: settings.appendingPathComponent(name),
                    encoding: .utf8
                )
            )
            #expect(
                source.occurrences(
                    of: "renamedSpaces: spaceRenamesToCarry"
                ) == 1,
                "\(name) hands no renames"
            )
        }
    }
}
