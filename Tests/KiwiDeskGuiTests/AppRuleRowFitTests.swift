import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An App Rules card's rows: name and rule on one line where the card
/// holds the widest of each, else every rule under its app's name
/// (#4152 ▸ lane 8d).
///
/// Main-actor spend: a hosted row per catalog and arrangement.
@Suite("App rule rows fit (#4152)", .serialized)
@MainActor
struct AppRuleRowFitTests {
    private typealias Fixture = ListPagesFixture

    @Test("the widest row decides for the card, and long values cut")
    func oneDecision() {
        let fit = AppRuleRowFit(scope: 60, value: 80, reach: 28)
        let need =
            SettingsMetrics.appRuleIdentityColumn
            + SettingsMetrics.appRuleScopeColumn + AppRuleRowFit.menuChrome
            + 80 + 28 + AppRuleDeleteButton.columnWidth
            + 6 * AppRuleRowFit.gap
        #expect(!fit.stacks(in: nil))
        #expect(!fit.stacks(in: need))
        #expect(fit.stacks(in: need - 1))
        // Under the names the scope gives up what no label needs.
        #expect(
            fit.scopeColumn(stacked: false)
                == SettingsMetrics.appRuleScopeColumn
        )
        #expect(
            fit.scopeColumn(stacked: true)
                == 60 + SettingsMetrics.appRuleScopeChrome
        )
        let widest = AppRuleRowFit(scope: 500, value: 80, reach: 46)
        #expect(
            widest.scopeColumn(stacked: true)
                == SettingsMetrics.appRuleScopeColumn
        )
        // The worst row still names a Space, cut or not.
        #expect(widest.stackedValue(in: AppRuleRowFit.goalInterior) > 60)
        #expect(
            AppRuleRowFit(scope: nil, value: 80, reach: 0)
                .stackedValue(in: 300)
                > AppRuleRowFit(scope: 60, value: 80, reach: 0)
                .stackedValue(in: 300)
        )
    }

    /// Short of a drawn row, a narrowing card would read the row's own
    /// width and never stack it.
    @Test("the counted width covers the drawn row in any catalog")
    func countedCoversTheDrawn() throws {
        defer { LocalizationManager.shared.select("en") }
        let model = try Fixture.rules()
        let page = AppRulesSection(model: model)
        for code in Fixture.codes {
            LocalizationManager.shared.select(code)
            for (name, fit, row) in [
                ("space", page.spaceFit, Self.space(page, stacked: false)),
                ("float", page.floatFit, Self.float(page, stacked: false)),
            ] {
                let drawn = Fixture.natural(row)
                #expect(drawn > 250, "\(code) \(name) drew nothing")
                #expect(!fit.stacks(in: drawn + 40), "\(code) \(name)")
                #expect(fit.stacks(in: drawn - 0.5), "\(code) \(name)")
            }
        }
    }

    @Test("both cards stack at the goal and stand on one line at the cap")
    func stacksAtTheGoal() throws {
        let page = AppRulesSection(model: try Fixture.rules())
        #expect(page.spaceFit.stacks(in: AppRuleRowFit.goalInterior))
        #expect(
            AppRuleRowFit(
                scopes: [AppRuleScopeWords.all],
                values: ["1"],
                readings: []
            )
            .stacks(in: SettingsTheme.contentMaxWidth - 56) == false
        )
        #expect(page.spaceFit.reach == GestureRowColumns.reachWarned)
    }

    @Test("a stacked rule fits under its name in any catalog")
    func stackedRulesFit() throws {
        defer { LocalizationManager.shared.select("en") }
        let page = AppRulesSection(model: try Fixture.rules())
        for code in Fixture.codes {
            LocalizationManager.shared.select(code)
            for row in [
                Self.space(page, stacked: true),
                Self.float(page, stacked: true),
            ] {
                let width = Fixture.natural(row)
                #expect(width > 150, "\(code) drew nothing")
                #expect(
                    width <= AppRuleRowFit.goalInterior,
                    "\(code): \(width) in \(AppRuleRowFit.goalInterior)"
                )
            }
        }
    }

    /// The button is the small one of Shortcuts, right before the trash
    /// (#4152), and the worded form is gone.
    @Test("the profile button stands before the trash in every list")
    func buttonBeforeTheTrash() throws {
        for path in [
            "Sections/AppRuleSpaceRow.swift",
            "Sections/AppRuleFloatRow.swift",
            "Sections/AppRulesSection+Automatic.swift",
        ] {
            let source = try ListPagesFitTests.source(path)
            let button = try #require(
                source.range(of: "RuleReachControl(", options: .backwards)
            )
            let spacer = try #require(
                source.range(
                    of: "Spacer(minLength:",
                    options: .backwards,
                    range: source.startIndex..<button.lowerBound
                )
            )
            let trash = try #require(
                source.range(
                    of: "AppRuleDeleteButton(",
                    range: button.upperBound..<source.endIndex
                )
            )
            #expect(spacer.upperBound < button.lowerBound, "\(path)")
            #expect(button.upperBound < trash.lowerBound, "\(path)")
        }
        let control = try ListPagesFitTests.source(
            "Components/AppRules/RuleReachControl.swift"
        )
        #expect(!control.contains("compact"))
        #expect(!control.contains("AppRuleMenuLabel("))
    }

    /// The titled row with the longest Space, the card's widest.
    private static func space(
        _ page: AppRulesSection,
        stacked: Bool
    ) -> AnyView {
        let row = page.spaceGroups.flatMap { $0 }.first { $0.fragment != nil }!
        return AnyView(
            SpaceRowHost(page: page, row: row, stacked: stacked)
        )
    }

    private static func float(
        _ page: AppRulesSection,
        stacked: Bool
    ) -> AnyView {
        AnyView(FloatRowHost(page: page, stacked: stacked))
    }
}

/// A row needs its page's focus bindings, which only a view has.
private struct SpaceRowHost: View {
    let page: AppRulesSection
    let row: SpaceRuleRow
    let stacked: Bool
    @FocusState private var focused: String?

    var body: some View {
        AppRuleSpaceRow(
            model: page.model,
            row: row,
            first: true,
            siblings: [],
            gates: page.gates,
            showsReach: page.showsReach,
            fit: page.spaceFit,
            stacked: stacked,
            composing: .constant(nil),
            onDelete: { _ in },
            onAdd: { _ in },
            returningRow: $focused
        )
    }
}

private struct FloatRowHost: View {
    let page: AppRulesSection
    let stacked: Bool
    @FocusState private var focused: String?

    var body: some View {
        AppRuleFloatRow(
            model: page.model,
            app: "com.apple.calculator",
            showsReach: page.showsReach,
            fit: page.floatFit,
            stacked: stacked,
            composingTitles: .constant(nil),
            onDelete: { _ in },
            returningRow: $focused
        )
    }
}
