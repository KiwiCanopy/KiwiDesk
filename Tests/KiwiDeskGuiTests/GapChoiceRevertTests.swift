import CoreGraphics
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The ↺ on a gap group's "Focus border width" row puts the group's
/// numbers back with the choice, so it asks while the list shows
/// those numbers in rows of their own, and only then (#4608).
///
/// Main-actor spend: one test model per case, no hosted view.
@MainActor
@Suite("A gap choice's ↺ asks for listed numbers (#4608)")
struct GapChoiceRevertTests {
    /// A saved group with the focus border's width, or without.
    private func model(
        _ group: GapGroup,
        follows: Bool
    ) -> SettingsModel {
        LocalizationManager.shared.select("en")
        let model = makeTestModel(root: .advanced)
        switch group {
        case .outer:
            model.cleanConfig.settings.gapsGlobal.outer.top = 9
            model.cleanConfig.settings.gapsGlobal.border.outer = follows
        case .inner:
            model.cleanConfig.settings.gapsGlobal.inner.vertical = 9
            model.cleanConfig.settings.gapsGlobal.border.inner = follows
        }
        model.config = model.cleanConfig
        return model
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

    /// Gives one number of `group` a value its siblings lack.
    private func nudge(_ group: GapGroup, in model: SettingsModel) {
        switch group {
        case .outer: model.config.settings.gapsGlobal.outer.left = 21
        case .inner:
            model.config.settings.gapsGlobal.inner.horizontal = 21
        }
    }

    private func rows(_ model: SettingsModel) -> [SettingsDiffRow] {
        SettingsDiffRowSource.rows(for: model)
    }

    @Test(
        "with numbers listed beside it the choice's ↺ asks",
        arguments: GapGroup.allCases
    )
    func asksOverListedNumbers(group: GapGroup) throws {
        let model = model(group, follows: true)
        toggle(group, false, in: model)
        nudge(group, in: model)
        let listed = rows(model)
        #expect(listed.count > 1)
        let choice = try #require(
            listed.first { $0.key == group.borderKey }
        )
        #expect(model.revertTakesGroup(choice))
        // A number's own ↺ takes that number alone.
        for row in listed where row.key != group.borderKey {
            #expect(!model.revertTakesGroup(row))
        }
        model.revert(choice)
        #expect(model.config == model.cleanConfig)
    }

    /// With the border off an uncheck keeps the stored numbers, so
    /// numbers that differ leave the choice as the one row.
    @Test(
        "listed alone, the choice goes back without a question",
        arguments: GapGroup.allCases
    )
    func aloneItDoesNotAsk(group: GapGroup) throws {
        let model = model(group, follows: true)
        model.cleanConfig.settings.borderStyle.enabled = false
        model.config = model.cleanConfig
        toggle(group, false, in: model)
        #expect(rows(model).map(\.key) == [group.borderKey])
        let row = try #require(rows(model).first)
        #expect(!model.revertTakesGroup(row))
        model.revert(row)
        #expect(model.config == model.cleanConfig)
    }

    /// Folded, the one row is all its ↺ takes.
    @Test(
        "a plain on or off is one row and never asks",
        arguments: GapGroup.allCases,
        [true, false]
    )
    func plainToggleDoesNotAsk(group: GapGroup, on: Bool) throws {
        let model = model(group, follows: !on)
        toggle(group, on, in: model)
        #expect(rows(model).map(\.key) == [group.master])
        let row = try #require(rows(model).first)
        #expect(!model.revertTakesGroup(row))
        model.revert(row)
        #expect(model.config == model.cleanConfig)
    }
}
