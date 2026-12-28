import Foundation
import Testing

@testable import KiwiDeskCore

/// A loss is told from what a profile ran before and runs now, less
/// what the page did to that very row on purpose (#4400).
extension KeyRowEvictedTests {
    private static let safari = "safari()"
    private static let mail = "mail()"
    private static let mine = "mine()"
    private static let calendar = "calendar()"

    /// What each profile loses to the page row that runs `taker`, once
    /// `edit` is made on Work's page.
    private func lost(
        to taker: String,
        base: [KeyBinding],
        own: [String: [KeyBinding]] = [:],
        workLeavesOut: [String] = [],
        _ edit: (inout KeyPageDraft) throws -> Void
    ) throws -> [String: String] {
        let desk = KeyDesk(
            base: layers(base),
            overrides: ["Work", "Home", "Travel"].map { name in
                (
                    name,
                    KeyLayerOverride(
                        layers: own[name].map(layers) ?? [],
                        removed: name == "Work"
                            ? [KeyLayer.defaultName: workLeavesOut] : [:]
                    )
                )
            }
        )
        var page = desk.page("Work", isLoaded: true)
        try edit(&page)
        let row = page.layers[0].bindings.first { $0.lua == taker }
        var snapshot = desk.snapshot
        snapshot.encodeKeys(page)
        let standing = snapshot.keyReach.rows[try #require(row).id]
        return try #require(standing).evicted.mapValues(\.binding.lua)
    }

    /// ⌥M is Work's and Home's together; ⌥S is Home's Calendar.
    @Test("a shortcut only the other profile has is named")
    func onlyTheirs() throws {
        let mine = row("alt+m", Self.mine)
        let found = try lost(
            to: Self.mine,
            base: [],
            own: [
                "Work": [mine],
                "Home": [mine, row("alt+s", Self.calendar)],
            ]
        ) { page in
            page.edit(try #require(page.id(Self.mine, "alt+m"))) {
                $0.combo = "alt+s"
            }
        }
        #expect(found == ["Home": Self.calendar])
    }

    @Test("a tick names what it takes in the ticked profile")
    func ticked() throws {
        let found = try lost(
            to: Self.mine,
            base: [],
            own: [
                "Work": [row("alt+s", Self.mine)],
                "Home": [row("alt+s", Self.calendar)],
                "Travel": [row("alt+s", Self.calendar)],
            ]
        ) { page in
            let id = try #require(page.id(Self.mine, "alt+s"))
            page.picks[id] = .listed(["Work", "Home"])
        }
        #expect(found == ["Home": Self.calendar])
    }

    @Test("a row trashed everywhere is not named")
    func trashedEverywhere() throws {
        let found = try lost(
            to: Self.mine,
            base: [row("alt+s", Self.safari)]
        ) { page in
            page.remove(try #require(page.id(Self.safari, "alt+s")))
            page.add(row("alt+s", Self.mine), to: KeyLayer.defaultName)
        }
        #expect(found.isEmpty)
    }

    @Test("a row edited into another action is not named")
    func newAction() throws {
        let found = try lost(
            to: Self.mine,
            base: [row("alt+s", Self.safari)]
        ) { page in
            page.edit(try #require(page.id(Self.safari, "alt+s"))) {
                $0.lua = Self.mine
            }
        }
        #expect(found.isEmpty)
    }

    @Test("a row cleared everywhere is not named")
    func clearedEverywhere() throws {
        let found = try lost(
            to: Self.mail,
            base: [row("alt+s", Self.safari), row("alt+m", Self.mail)]
        ) { page in
            page.edit(try #require(page.id(Self.safari, "alt+s"))) {
                $0.combo = ""
            }
            page.edit(try #require(page.id(Self.mail, "alt+m"))) {
                $0.combo = "alt+s"
            }
        }
        #expect(found.isEmpty)
    }

    /// Home's own row on ⌥F stands in for Safari, which moved there.
    @Test("a row the page moved is not put on its old key's new row")
    func movedAway() throws {
        let found = try lost(
            to: Self.mail,
            base: [row("alt+s", Self.safari), row("alt+m", Self.mail)],
            own: ["Home": [row("alt+f", Self.calendar)]]
        ) { page in
            page.edit(try #require(page.id(Self.safari, "alt+s"))) {
                $0.combo = "alt+f"
            }
            page.edit(try #require(page.id(Self.mail, "alt+m"))) {
                $0.combo = "alt+s"
            }
        }
        #expect(found.isEmpty)
    }

    /// Two rows of the page on ⌥S, the one kept here listed first.
    @Test(
        "of two rows on one key, the one that reaches them is named",
        arguments: [mine, mail]
    )
    func reachingRow(_ taker: String) throws {
        let found = try lost(
            to: taker,
            base: [row("alt+s", Self.safari), row("alt+m", Self.mail)],
            own: ["Work": [row("alt+n", Self.mine)]],
            workLeavesOut: ["alt+s"]
        ) { page in
            page.edit(try #require(page.id(Self.mine, "alt+n"))) {
                $0.combo = "alt+s"
            }
            page.edit(try #require(page.id(Self.mail, "alt+m"))) {
                $0.combo = "alt+s"
            }
            page.layers[0].bindings.sort { a, _ in a.lua == Self.mine }
        }
        #expect(
            found
                == (taker == Self.mail
                    ? ["Home": Self.safari, "Travel": Self.safari] : [:])
        )
    }

    @Test("a chord a key sequence keeps is not named")
    func refused() throws {
        let mine = row("alt+m", Self.mine)
        let found = try lost(
            to: Self.mine,
            base: [],
            own: [
                "Work": [mine],
                "Home": [mine, sequence("alt+s", Self.calendar)],
            ]
        ) { page in
            page.edit(try #require(page.id(Self.mine, "alt+m"))) {
                $0.combo = "alt+s"
            }
        }
        #expect(found.isEmpty)
    }

    @Test("an action with another key there is not named")
    func secondKey() throws {
        let mine = row("alt+m", Self.mine)
        let found = try lost(
            to: Self.mine,
            base: [],
            own: [
                "Work": [mine],
                "Home": [
                    mine, row("alt+s", Self.calendar),
                    row("alt+c", Self.calendar),
                ],
            ]
        ) { page in
            page.edit(try #require(page.id(Self.mine, "alt+m"))) {
                $0.combo = "alt+s"
            }
        }
        #expect(found.isEmpty)
    }

    /// Home repeats the shared row in words of its own, and is ticked.
    @Test("an edit of a profile's own copy is not named")
    func ownCopy() throws {
        var copy = row("alt+s", Self.safari)
        copy.desc = "Browser"
        let found = try lost(
            to: Self.mine,
            base: [row("alt+s", Self.safari)],
            own: ["Home": [copy]]
        ) { page in
            let id = try #require(page.id(Self.safari, "alt+s"))
            page.picks[id] = .listed(["Work", "Home"])
            page.edit(id) { $0.lua = Self.mine }
        }
        #expect(found.isEmpty)
    }
}
