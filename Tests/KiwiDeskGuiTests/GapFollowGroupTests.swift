import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// "Focus border width" in Settings (#4608): what a click writes,
/// how the unsaved change reads and goes back, and that a border edit
/// in the draft lays nothing out.
///
/// Main-actor spend: a few test models, no hosted view.
@Suite("Focus border width in Settings (#4608)", .tags(.census))
@MainActor
struct GapFollowGroupTests {
    private func model() -> SettingsModel {
        LocalizationManager.shared.select("en")
        return makeTestModel(root: .advanced)
    }

    private func toggle(
        _ group: GapGroup,
        _ on: Bool,
        in model: SettingsModel
    ) {
        model.config.settings.gapsGlobal.follow(
            group,
            on,
            style: model.config.settings.borderStyle,
            saved: model.diffBaseline.settings.gapsGlobal
        )
    }

    private func rows(_ model: SettingsModel) -> [SettingsDiffRow] {
        SettingsDiffRowSource.rows(for: model)
    }

    @Test("unchecked, the slider starts from the value just shown")
    func uncheckTakesTheShownValue() {
        let model = model()
        toggle(.outer, true, in: model)
        #expect(model.config.settings.gaps(for: nil).outer.top == 5)
        toggle(.outer, false, in: model)
        #expect(model.config.settings.gapsGlobal.outer.top == 5)
        #expect(!model.config.settings.gapsGlobal.border.outer)
        #expect(model.config.settings.gapsGlobal.inner.vertical == 10)
    }

    @Test("with the border off it starts from the number last stored")
    func uncheckWithoutABorder() {
        let model = model()
        toggle(.inner, true, in: model)
        model.config.settings.borderStyle.enabled = false
        #expect(model.config.settings.gaps(for: nil).inner.vertical == 0)
        toggle(.inner, false, in: model)
        #expect(model.config.settings.gapsGlobal.inner.vertical == 10)
    }

    @Test("checking is one row that names the choice", arguments: [0, 7])
    func checkingIsOneRow(offset: CGFloat) throws {
        let model = model()
        // Edges that differ beneath stay one row too.
        model.cleanConfig.settings.gapsGlobal.outer.top += offset
        model.config = model.cleanConfig
        toggle(.outer, true, in: model)
        let row = try #require(rows(model).first)
        #expect(rows(model).count == 1)
        #expect(row.key == .gaps(.outer))
        #expect(row.oldValue == (offset == 0 ? "10 pt" : "mixed"))
        #expect(row.newValue == "Focus border width")
    }

    @Test("unchecking is one row, and its undo brings the choice back")
    func uncheckingRevertsAsOne() throws {
        let model = model()
        var saved = GapSetting.uniform(33)
        saved.border = .init(outer: true, inner: true)
        model.cleanConfig.settings.gapsGlobal = saved
        model.config = model.cleanConfig
        toggle(.inner, false, in: model)
        let row = try #require(rows(model).first)
        #expect(rows(model).count == 1)
        #expect(row.oldValue == "Focus border width")
        #expect(row.newValue == "5 pt")
        for key in [SettingKey.gaps(.inner), .gaps(.innerBorder)] {
            toggle(.inner, false, in: model)
            SettingsRevertRegister.writers[key]?.apply(model, nil)
            #expect(model.config.settings.gapsGlobal == saved, "\(key)")
        }
    }

    @Test("unchecked and checked again, nothing is unsaved")
    func checkedAgainIsClean() {
        let model = model()
        model.cleanConfig.settings.gapsGlobal = .uniform(33)
        model.cleanConfig.settings.gapsGlobal.border = .init(
            outer: true,
            inner: true
        )
        model.config = model.cleanConfig
        for group in GapGroup.allCases {
            toggle(group, false, in: model)
            #expect(!rows(model).isEmpty)
            toggle(group, true, in: model)
            #expect(rows(model).isEmpty)
        }
    }

    /// The width slider writes the draft at every step; the desk
    /// moves on Save alone.
    @Test("dragging the border's width in Settings lays nothing out")
    func widthDragRunsNoPass() {
        let model = model()
        model.core.tiler.settings.gapsGlobal.border = .init(
            outer: true,
            inner: true
        )
        model.config.settings = model.core.tiler.settings
        model.cleanConfig = model.config
        let live = model.core.tiler.settings
        let meter = WorkMeter(now: { 0 })
        model.core.tiler.meter = meter
        for width in stride(from: CGFloat(5), through: 15, by: 0.5) {
            model.config.settings.borderStyle.width = width
        }
        #expect(model.config.settings.gaps(for: nil) == .uniform(15))
        #expect(model.core.tiler.settings == live)
        func passes() -> Int {
            let counts = meter.snapshot(reset: false).counts
            return Int(counts.retiles + counts.passesHeld)
        }
        #expect(passes() == 0)
        // The meter counts: the same edit by command is one pass.
        model.core.execute("border.set_width", args: [.number(9)])
        #expect(passes() == 1)
    }

    /// A plain look, then one whose gaps follow: the draft follows as
    /// the saved profile does, so no unseen number is left unsaved.
    @Test("a look that returns to following gaps leaves nothing unsaved")
    func lookReturnsToFollowing() {
        let model = model()
        model.config.settings.gapsGlobal = .uniform(33)
        model.config.settings.gapsGlobal.border.outer = true
        model.cleanConfig = model.config
        let following = ShelfLook.current(
            named: "Mine",
            in: model.config.settings
        )
        var plain = model.config.settings
        plain.gapsGlobal = .uniform(10)
        model.applyLook(ShelfLook.current(named: "Plain", in: plain))
        #expect(!model.config.settings.gapsGlobal.border.outer)
        model.applyLook(following)
        #expect(
            model.config.settings.gapsGlobal
                == model.cleanConfig.settings.gapsGlobal
        )
    }

    @Test("the card's picture and sliders read the gaps in force")
    func surfacesReadTheResult() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        // A reader of the stored choice: an editor, a diff or a copy.
        // Anything that draws gaps reads `gaps(for:)`.
        let allowed: Set<String> = [
            "GapsEditor.swift", "GapsBordersGates.swift",
            "SpaceOverrideRows.swift",
            "SettingsRevertRegister+Appearance.swift",
            "SettingsValueReadout+Gaps.swift", "SettingKey+Gaps.swift",
            "SimpleCoverage+Look.swift", "SettingsDraftDiff.swift",
            "SettingsModel+Look.swift",
        ]
        #expect(try Self.readers(under: root) == allowed)
        // The editor is allowed for its writes: what it shows is the
        // one `gaps` the picture and every slider take.
        let editor = try SourceScan.strippedSource(
            at: root.appendingPathComponent(
                "Settings/Components/GapsAndBorders/GapsEditor.swift"
            )
        )
        #expect(
            editor.contains(
                "var gaps: Gaps { model.config.settings.gaps(for: nil) }"
            )
        )
    }

    /// A Core reader of the stored numbers compiles and is right until
    /// a gap follows the border, so each is named here: a codec, a
    /// writer, a copy or the resolver itself.
    @Test("whatever lays out gaps in Core reads the gaps in force")
    func coreReadsTheResult() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        let allowed: Set<String> = [
            "ChangedSettings+Schema.swift", "KiwiCore+Config.swift",
            "KiwiCore+BorderCommands.swift", "KiwiCore+GapCommands.swift",
            "LookKeys.swift", "ShelfLook+Apply.swift",
            "ShelfLook+Unpick.swift", "StandardLayout+Tuning.swift",
            "TilingSettings.swift", "TilingSettings+Coding.swift",
            "TilingSettings+Encoding.swift",
            "TilingSettings+Resolution.swift",
            "TilingSettings+SpaceOverrideReset.swift",
            "TilingSettings+SpaceRename.swift",
            "TilingSettings+SpaceResolved.swift",
        ]
        #expect(try Self.readers(under: root) == allowed)
    }

    /// The files under `root` that name the stored gaps.
    private static func readers(under root: URL) throws -> Set<String> {
        var readers: Set<String> = []
        for url in try SourceScan.censusSources(under: root) {
            let source = try SourceScan.strippedSource(at: url)
            if ["gapsGlobal", "gapsOverride"].contains(
                where: source.contains
            ) {
                readers.insert(url.lastPathComponent)
            }
        }
        return readers
    }
}
