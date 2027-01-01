import Foundation
import Testing

@testable import KiwiDeskCore

/// "Remove from every profile" takes the shortcut from every profile the
/// checklist counts: each that runs it on that key, shared or its own
/// (#4420, #4440).
@Suite("An answer for every profile reaches each one (#4420, #4440)")
struct KeyRowCountedTests {
    private static let safari = "safari()"

    /// Safari on ⌥S everywhere, in Home with words of its own.
    private func worded() -> KeyDesk {
        var home = KeyLayerOverride(
            layers: KeyDesk.layers([("alt+s", Self.safari)])
        )
        home.layers[0].bindings[0].desc = "Browser"
        return KeyDesk(
            base: KeyDesk.layers([("alt+s", Self.safari)]),
            overrides: [("Work", nil), ("Home", home), ("Travel", nil)]
        )
    }

    /// Home follows the shared ⌥M; Work and Travel leave it out and own
    /// one that runs the same.
    private func mixed(travelOwns: Bool = true) -> KeyDesk {
        let mine = KeyLayerOverride(
            layers: KeyDesk.layers([("alt+m", Self.safari)]),
            removed: [KeyLayer.defaultName: ["alt+m"]]
        )
        return KeyDesk(
            base: KeyDesk.layers([("alt+m", Self.safari)]),
            overrides: [
                ("Work", mine), ("Home", nil),
                ("Travel", travelOwns ? mine : nil),
            ]
        )
    }

    private func edited(
        _ start: KeyDesk,
        _ chord: String,
        _ edit: (inout KeyPageDraft, UUID) -> Void
    ) throws -> KeyDesk {
        var desk = start
        var page = desk.page("Work")
        edit(&page, try #require(page.id(Self.safari, chord)))
        desk.save(page)
        return desk
    }

    @Test("a × clears a copy in a profile's own words")
    func clearedCopy() throws {
        let desk = try edited(worded(), "alt+s") { page, id in
            page.edit(id) { $0.combo = "" }
        }
        for name in ["Work", "Home", "Travel"] {
            #expect(desk.runs(name) == [" safari()"], "\(name)")
        }
        let home = desk.layers("Home").flatMap(\.bindings)
        #expect(home.map(\.desc) == ["Browser"])
    }

    /// Home's file spells the shared chord another way (#4396).
    @Test("a copy counts in another spelling", arguments: [true, false])
    func otherSpelling(_ isTrash: Bool) throws {
        let start = KeyDesk(
            base: KeyDesk.layers([("alt+s", Self.safari)]),
            overrides: [
                ("Work", nil),
                (
                    "Home",
                    KeyLayerOverride(
                        layers: KeyDesk.layers([("option+s", Self.safari)])
                    )
                ),
            ]
        )
        let desk = try edited(start, "alt+s") { page, id in
            if isTrash {
                page.drop(id, .everywhere)
            } else {
                page.edit(id) { $0.combo = "" }
            }
        }
        #expect(desk.runs("Home") == (isTrash ? [] : [" safari()"]))
    }

    @Test("a × kept here clears no copy")
    func clearedHere() throws {
        let desk = try edited(worded(), "alt+s") { page, id in
            page.released = [id]
            page.edit(id) { $0.combo = "" }
        }
        #expect(desk.runs("Home") == ["alt+s safari()"])
        #expect(desk.runs("Travel") == ["alt+s safari()"])
    }

    @Test("a × on a row ticked for some leaves the rest")
    func clearedListed() throws {
        let desk = try edited(worded(), "alt+s") { page, id in
            page.edit(id) { $0.combo = "" }
            page.picks[id] = .listed(["Work", "Travel"])
        }
        #expect(desk.runs("Home") == ["alt+s safari()"])
    }

    @Test("a trash takes the shared row along")
    func trashedOwn() throws {
        let desk = try edited(mixed(), "alt+m") { $0.drop($1, .everywhere) }
        for name in ["Work", "Home", "Travel", nil] {
            #expect(desk.runs(name).isEmpty, "\(name ?? "base")")
        }
    }

    @Test("a × takes the shared row's key along")
    func clearedOwn() throws {
        let desk = try edited(mixed(), "alt+m") { page, id in
            page.edit(id) { $0.combo = "" }
        }
        for name in ["Work", "Home", "Travel"] {
            #expect(desk.runs(name) == [" safari()"], "\(name)")
        }
    }

    @Test("a trash for the named leaves a named follower out")
    func trashedNamed() throws {
        let desk = try edited(mixed(), "alt+m") {
            $0.drop($1, .from(["Work", "Home"]))
        }
        #expect(desk.runs("Home").isEmpty)
        #expect(desk.runs("Travel") == ["alt+m safari()"])
    }

    /// Nobody was asked, since no other profile has it as its own.
    @Test("a row only this page owns goes here alone")
    func trashedAlone() throws {
        let desk = try edited(mixed(travelOwns: false), "alt+m") {
            $0.drop($1, .everywhere)
        }
        #expect(desk.runs("Work").isEmpty)
        #expect(desk.runs("Home") == ["alt+m safari()"])
    }

    @Test("what an answer took is no loss", arguments: [true, false])
    func notEvicted(_ isTrash: Bool) throws {
        let desk = mixed()
        var page = desk.page("Work")
        let id = try #require(page.id(Self.safari, "alt+m"))
        if isTrash {
            page.drop(id, .everywhere)
        } else {
            page.edit(id) { $0.combo = "" }
        }
        let new = KeyBinding(combo: "alt+m", lua: "new()")
        page.add(new, to: KeyLayer.defaultName)
        page.picks[new.id] = .everyProfile(["Work", "Home", "Travel"])
        var snapshot = desk.snapshot
        snapshot.encodeKeys(page)
        let row = try #require(snapshot.keyReach.rows[new.id])
        #expect(row.evicted.isEmpty)
    }
}
