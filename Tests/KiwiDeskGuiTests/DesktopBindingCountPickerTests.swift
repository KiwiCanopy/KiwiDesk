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
        connected: Int? = nil
    ) -> BindingCounts {
        BindingCounts(
            leading: leading,
            others: others,
            connected: connected
        )
    }

    private func entry(_ name: String, _ count: Int) -> DesktopBinding.Entry {
        .init(id: .legacy(name: name), name: name, count: count)
    }

    /// The connected count leads, known to a profile or not; the
    /// others ascend; with no display reading none is connected.
    @Test("choices lead with the connected count")
    func choicesLeadWithConnected() {
        #expect(
            ProfilesFamilyRows.countChoices(
                counts(leading: 2, others: [1, 3], connected: 2)
            ) == [2, 1, 3]
        )
        // No profile knows the connected count: it still leads,
        // so the caption can say so under its own name.
        #expect(
            ProfilesFamilyRows.countChoices(
                counts(leading: nil, others: [3, 1], connected: 2)
            ) == [2, 1, 3]
        )
        #expect(
            ProfilesFamilyRows.countChoices(
                counts(leading: nil, others: [1, 2])
            ) == [1, 2]
        )
        // One count known and connected: one choice, so no menu.
        #expect(
            ProfilesFamilyRows.countChoices(
                counts(leading: 1, others: [], connected: 1)
            ) == [1]
        )
    }

    /// The connected count is Core's fit reading, taken once:
    /// none with no display reading.
    @Test("the connected count is read once, through Core")
    func connectedIsCores() {
        let profiles = DesktopBindingFixture.profiles
        #expect(
            ProfilesFamilyRows.bindingCounts(
                profiles: profiles,
                connected: 0
            ).connected == nil
        )
        #expect(
            ProfilesFamilyRows.bindingCounts(
                profiles: profiles,
                connected: 4
            ).connected == 4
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

    /// Every count group draws under exactly one choice and the
    /// orphans under each, so the menu reaches every instance the
    /// census lists — over the union, since each pick alone can be
    /// right while a group falls through all of them.
    @Test("the choices reach every group exactly once")
    func choicesReachEveryGroup() {
        let rows = ProfilesFamilyRows.desktops(
            onMain: [1],
            keys: [1: live],
            present: [live, .number(1)],
            screens: [:],
            bindings: [
                live: DesktopBinding(
                    entries: [entry("Laptop", 1), entry("Gone", 4)],
                    desktop: 1
                )
            ]
        )
        for connected in [0, 1, 2, 5] {
            let counts = ProfilesFamilyRows.bindingCounts(
                profiles: DesktopBindingFixture.profiles,
                connected: connected
            )
            let all = ProfilesFamilyRows.bindingGroups(
                rows: rows,
                counts: counts,
                resolver: BindingResolver(
                    counts: ["Laptop": 1, "Dual": 2, "Triple": 3]
                )
            )
            let choices = ProfilesFamilyRows.countChoices(counts)
            let drawn = choices.map {
                ProfilesFamilyRows.groups(all, showing: $0)
            }
            for group in all {
                let times = drawn.filter { $0.contains(group) }.count
                if case .orphans = group {
                    #expect(times == choices.count)
                } else {
                    #expect(times == 1, "\(group) at \(connected)")
                }
            }
        }
    }

    /// An entry pinned to a count no saved profile knows draws
    /// under no choice, so it is an orphan, cleared from its row.
    @Test("an entry at an unknown count is an orphan")
    func unknownCountIsAnOrphan() throws {
        let (card, model) = DesktopBindingFixture.makeCard()
        model.config.profileBindings[live] = DesktopBinding(
            entries: [entry("Laptop", 1), entry("Laptop", 4)],
            desktop: 1
        )
        let resolver = card.bindingResolver
        let counts = card.counts
        #expect(
            ProfilesFamilyRows.isOrphan(
                entry("Laptop", 4),
                counts: counts,
                resolver: resolver
            )
        )
        #expect(
            !ProfilesFamilyRows.isOrphan(
                entry("Laptop", 1),
                counts: counts,
                resolver: resolver
            )
        )
        // Listed under its count, never as a missing profile.
        let groups = ProfilesFamilyRows.bindingGroups(
            rows: card.desktopRows,
            counts: counts,
            resolver: resolver
        )
        guard case .orphans(let orphans)? = groups.last else {
            Issue.record("no orphan group")
            return
        }
        #expect(orphans.map(\.strayCount) == [4])
        #expect(orphans.map(\.unreadable) == [false])
        #expect(card.boundName(key: live, slot: .orphan("Laptop")) != nil)
        card.write(nil, key: live, slot: .orphan("Laptop"))
        let left = try #require(model.config.profileBindings[live])
        #expect(left.entries.map(\.count) == [1])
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
            counts: counts(leading: 2, others: [1, 3], connected: 2),
            resolver: BindingResolver(counts: ["Laptop": 1])
        )
        try #require(all.count == 4)
        #expect(
            ProfilesFamilyRows.groups(all, showing: 1) == [all[1], all[3]]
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
            entries: [entry("Laptop", 1)],
            desktop: 1
        )
        #expect(
            card.boundName(key: live, slot: .count(1, setup: nil))
                == "Laptop"
        )
        #expect(card.boundName(key: live, slot: .count(2, setup: nil)) == nil)
        // An unpinned entry is the orphan row's, under no count.
        model.config.profileBindings[live] = DesktopBinding(
            entries: [.init(id: .legacy(name: "Gone"), name: "Gone")],
            desktop: 1
        )
        #expect(card.boundName(key: live, slot: .count(1, setup: nil)) == nil)
    }

    /// The view's half: the menu sits outside the card's dim — it
    /// writes nothing — the rows are the narrowed groups, the
    /// caption speaks only while the connected count shows, and a
    /// pick of the connected count stores none, so the card
    /// follows a screen change.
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
        #expect(
            card.contains("countMenurows.modifier(GreyOut(active:")
        )
        #expect(card.contains("ForEach(shownGroups,"))
        #expect(card.contains("ProfilesFamilyRows.groups("))
        #expect(card.contains("showing:shownCount"))
        let menu = try squashed("DesktopsGroup+CountPicker.swift")
        #expect(menu.contains("countChoices.count>1,"))
        #expect(menu.contains("ProfilesFamilyRows.countChoices(counts)"))
        #expect(menu.contains("ProfilesFamilyRows.shownCount("))
        #expect(
            menu.contains("pickedCount=$0==countChoices.first?nil:$0")
        )
        #expect(menu.contains("Text(countTitle(count)).tag(count)"))
        #expect(menu.contains("spokenValue:countTitle(shown)"))
        // As wide as its widest choice, so a pick never moves it
        // (#3769): every choice measured hidden, the live pop-up
        // laid over them at their width.
        #expect(
            menu.contains(
                "ForEach(countChoices,id:\\.self){countPicker(label,"
                    + ".constant($0)).hidden()}}.accessibilityHidden(true)"
                    + ".overlay(alignment:.leading){countPicker("
            )
        )
        #expect(
            menu.contains(".frame(maxWidth:.infinity,alignment:.leading)")
        )
        #expect(menu.contains("ifcount==counts.connected{"))
        #expect(card.contains("!$0.unreadable&&$0.strayCount==nil"))
        // The stray header with the list it heads: the count
        // groups' header spells the same call.
        #expect(
            card.contains(
                "SettingsGroupHeader(countTitle(count))ForEach("
                    + "stray.filter{$0.strayCount==count}"
            )
        )
        // One dim, over the rows alone: an outer one would grey
        // the menu with the needle above still matching.
        #expect(card.components(separatedBy: "GreyOut(").count == 2)
        let write = try squashed("DesktopsGroup+Write.swift")
        #expect(write.contains("ProfilesFamilyRows.isOrphan("))
    }
}
