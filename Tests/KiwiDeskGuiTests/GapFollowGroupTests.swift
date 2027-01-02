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
        let counts = meter.snapshot(reset: false).counts
        #expect(counts.retiles + counts.passesHeld == 0)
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
            "SimpleCoverage+Look.swift",
        ]
        var readers: Set<String> = []
        for url in try SourceScan.censusSources(under: root)
        where try SourceScan.strippedSource(at: url)
            .contains("gapsGlobal")
        {
            readers.insert(url.lastPathComponent)
        }
        #expect(readers == allowed)
    }
}
