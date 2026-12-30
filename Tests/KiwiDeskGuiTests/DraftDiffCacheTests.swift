import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// `SettingsModel.draftDiff` serves the last walk while its inputs
/// stand still (#3060). These hold that a write to any input it
/// reads is a new walk, the pill's rows reading the same diff.
@Suite("Draft diff cache")
@MainActor
struct DraftDiffCacheTests {
    @Test("an edit after a read is in the next read")
    func editAfterReadIsSeen() {
        let model = makeTestModel()
        #expect(model.draftDiff.changedSettings.isEmpty)
        model.config.settings.kiwishelf.minimum += 5
        #expect(!model.draftDiff.changedSettings.isEmpty)
        #expect(model.draftChangeCount >= 1)
        // The rows the pill lists read the same diff.
        #expect(!SettingsDiffRowSource.rows(for: model).isEmpty)
    }

    @Test("a moved baseline is a new walk")
    func baselineMoveIsSeen() {
        let model = makeTestModel()
        model.config.settings.kiwishelf.minimum += 5
        #expect(!model.draftDiff.changedSettings.isEmpty)
        model.cleanConfig = model.config
        #expect(model.draftDiff.changedSettings.isEmpty)
    }

    @Test("a Lua edit is a new walk")
    func luaEditIsSeen() {
        let model = makeTestModel()
        #expect(!model.draftDiff.luaChanged)
        model.luaSource = model.cleanLuaSource + "\n-- edited"
        #expect(model.draftDiff.luaChanged)
    }

    /// Every write to an input is a new walk, an `==`-equal one
    /// included: `GuiConfig ==` skips fields the walk reads (a
    /// binding's id, a Desktop entry's name), so the cache keys on the
    /// writes rather than the values.
    @Test("every write to an input is a new walk")
    func everyWriteIsANewWalk() {
        let model = makeTestModel()
        let writes: [(String, () -> Void)] = [
            ("config", { model.config = model.config }),
            ("cleanConfig", { model.cleanConfig = model.cleanConfig }),
            ("luaSource", { model.luaSource = model.luaSource }),
            (
                "cleanLuaSource",
                { model.cleanLuaSource = model.cleanLuaSource }
            ),
            ("draftLog", { model.draftLog = model.draftLog }),
        ]
        for (name, write) in writes {
            _ = model.draftDiff
            #expect(model.draftMemo.value != nil, "\(name)")
            write()
            #expect(
                model.draftMemo.value == nil,
                "\(name) kept the last walk"
            )
        }
    }

    /// Unchanged inputs are served from the last walk: a value the
    /// walk could not produce — Lua changed while it is not — comes
    /// back as stored.
    @Test("a read with no write is served from the last walk")
    func unchangedReadIsServed() {
        let model = makeTestModel()
        #expect(!model.draftDiff.luaChanged)
        var seeded = SettingsDraftDiff()
        seeded.luaChanged = true
        model.draftMemo.value = seeded
        #expect(model.draftDiff.luaChanged)
    }

    /// The pill's rows take the cached walk rather than one of their
    /// own: a direct call is right and walks both configs per render.
    @Test("the pill's rows read the cached diff")
    func rowsReadTheCache() throws {
        let source = SourceScan.stripComments(
            try String(
                contentsOf: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Settings/SettingsDiffRowSource.swift"
                    ),
                encoding: .utf8
            )
        )
        .filter { !$0.isWhitespace }
        #expect(source.contains("letdiff=model.draftDiff"))
        #expect(!source.contains("SettingsDraftDiff.between("))
    }

    /// The inputs that drop the memo are `between`'s parameters, read
    /// from both declarations: a parameter added there without a
    /// `bump()` beside its property would be served stale.
    @Test("every input the walk takes drops the memo")
    func memoInputsAreTheWalksParameters() throws {
        let walk = try Self.source("SettingsDraftDiff.swift")
        let start = try #require(walk.range(of: "staticfuncbetween("))
        let end = try #require(
            walk.range(
                of: ")->SettingsDraftDiff",
                range: start.upperBound..<walk.endIndex
            )
        )
        let parameters = Set(
            walk[start.upperBound..<end.lowerBound]
                .split(separator: ",")
                .compactMap { $0.split(separator: ":").first.map(String.init) }
        )
        #expect(!parameters.isEmpty)
        // Each stored property's declaration runs to the next one.
        let model = try Self.source("SettingsModel.swift")
        var bumping: Set<String> = []
        for piece in model.components(separatedBy: "var").dropFirst() {
            let name = String(piece.prefix { $0.isLetter || $0.isNumber })
            if piece.contains("didSet{"), piece.contains("draftMemo.bump()") {
                bumping.insert(name)
            }
        }
        #expect(bumping == parameters)
    }

    private static func source(_ file: String) throws -> String {
        SourceScan.stripComments(
            try String(
                contentsOf: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Settings/\(file)"
                    ),
                encoding: .utf8
            )
        )
        .filter { !$0.isWhitespace }
    }
}
