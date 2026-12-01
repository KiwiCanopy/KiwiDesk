import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Desktops card's Screen count menu (#3644 ruling 6): one
/// count's bindings at a time, the connected count first and by
/// default, and a menu only where there are two counts to choose.
@MainActor
@Suite("Desktop binding screen-count picker (#3644)")
struct DesktopBindingCountPickerTests {
    private let live = DesktopBindingFixture.live

    private func counts(
        leading: Int?,
        others: [Int],
        unknown: Bool = false
    ) -> BindingCounts {
        BindingCounts(
            leading: leading,
            others: others,
            displaysUnknown: unknown
        )
    }

    /// The connected count leads, known to a profile or not; the
    /// others ascend; with no display reading none is connected.
    @Test("choices lead with the connected count")
    func choicesLeadWithConnected() {
        #expect(
            ProfilesFamilyRows.countChoices(
                counts(leading: 2, others: [1, 3]),
                connected: 2
            ) == [2, 1, 3]
        )
        // No profile knows the connected count: it still leads,
        // so the caption can say so under its own name.
        #expect(
            ProfilesFamilyRows.countChoices(
                counts(leading: nil, others: [3, 1]),
                connected: 2
            ) == [2, 1, 3]
        )
        #expect(
            ProfilesFamilyRows.countChoices(
                counts(leading: nil, others: [1, 2], unknown: true),
                connected: 0
            ) == [1, 2]
        )
        // One count known and connected: one choice, so no menu.
        #expect(
            ProfilesFamilyRows.countChoices(
                counts(leading: 1, others: []),
                connected: 1
            ) == [1]
        )
    }

    /// A pick holds while it is a choice; otherwise the first
    /// choice, the connected count, shows.
    @Test("the pick holds while offered, else the first choice")
    func shownCountFallsBack() {
        #expect(
            ProfilesFamilyRows.shownCount(picked: nil, choices: [2, 1])
                == 2
        )
        #expect(
            ProfilesFamilyRows.shownCount(picked: 1, choices: [2, 1])
                == 1
        )
        #expect(
            ProfilesFamilyRows.shownCount(picked: 3, choices: [2, 1])
                == 2
        )
        #expect(
            ProfilesFamilyRows.shownCount(picked: nil, choices: [])
                == nil
        )
    }

    /// Only the shown count's group draws; the orphans stay below
    /// whatever is picked.
    @Test("one count's group draws, the orphans always")
    func groupsNarrowToTheShownCount() throws {
        let rows = ProfilesFamilyRows.desktops(
            onMain: [1],
            keys: [1: live],
            present: [live, .number(1)],
            screens: [:],
            bindings: [
                live: DesktopBinding(
                    profiles: ["Vanished"],
                    desktop: 1
                )
            ]
        )
        let all = ProfilesFamilyRows.bindingGroups(
            rows: rows,
            counts: counts(leading: 2, others: [1, 3]),
            resolver: BindingResolver(counts: ["Laptop": 1])
        )
        try #require(all.count == 4)
        let shown = ProfilesFamilyRows.groups(all, showing: 1)
        #expect(shown == [all[1], all[3]])
        #expect(
            shown.last.map { group in
                if case .orphans = group { return true }
                return false
            } == true
        )
        #expect(ProfilesFamilyRows.groups(all, showing: nil) == [all[3]])
    }

    /// A binding pinned to one count names its profile under that
    /// count alone (#3644 roadmap ruling 2: a pre-6.0.0 binding is
    /// pinned at the upgrade and shows under the count it got).
    @Test("a pinned entry shows under its own count only")
    func pinnedEntryShowsUnderItsCount() {
        let (card, model) = DesktopBindingFixture.makeCard()
        model.config.profileBindings[live] = DesktopBinding(
            entries: [
                .init(id: .legacy(name: "Laptop"), name: "Laptop", count: 1)
            ],
            desktop: 1
        )
        let row = card.desktopRows.first { $0.key == live }!
        #expect(card.bound(row, slot: .count(1, setup: nil)) == "Laptop")
        #expect(card.bound(row, slot: .count(2, setup: nil)) == nil)
    }

    /// The view's half: the menu is drawn above the rows, the rows
    /// are the narrowed groups, the caption speaks only while the
    /// connected count shows, and the menu offers the derived
    /// choices under their titles.
    @Test("the card draws the menu over the shown groups")
    func cardWiring() throws {
        func squashed(_ name: String) throws -> String {
            let path = SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/Profiles/"
                        + name
                )
            return SourceScan.stripComments(
                try String(contentsOf: path, encoding: .utf8)
            )
            .split(whereSeparator: \.isWhitespace)
            .joined()
        }
        let card = try squashed("DesktopsGroup.swift")
        #expect(card.contains("countMenuif"))
        #expect(card.contains("ForEach(shownGroups,"))
        #expect(card.contains("ProfilesFamilyRows.groups("))
        #expect(card.contains("showing:shownCount"))
        #expect(card.contains("shownCount==model.displays.count{"))
        let menu = try squashed("DesktopsGroup+CountPicker.swift")
        #expect(menu.contains("ifcountChoices.count>1,"))
        #expect(menu.contains("ProfilesFamilyRows.countChoices("))
        #expect(menu.contains("ProfilesFamilyRows.shownCount("))
        #expect(menu.contains("set:{pickedCount=$0}"))
        #expect(menu.contains("Text(countTitle(count)).tag(count)"))
        #expect(menu.contains("spokenValue:countTitle(shown)"))
    }
}
