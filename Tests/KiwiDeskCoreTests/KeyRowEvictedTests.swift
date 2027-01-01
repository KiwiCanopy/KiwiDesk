import Foundation
import Testing

@testable import KiwiDeskCore

/// Which profiles lose what to the row that takes a chord (#4382).
@Suite("What a key's new row takes from others (#4382)")
struct KeyRowEvictedTests {
    private static let layer = KeyLayer.defaultName

    func row(_ combo: String, _ lua: String) -> KeyBinding {
        KeyBinding(combo: combo, lua: lua)
    }

    func sequence(_ leader: String, _ lua: String) -> KeyBinding {
        KeyBinding(combo: leader, kind: .sequence, steps: [row("a", lua)])
    }

    func layers(_ rows: [KeyBinding]) -> [KeyLayer] {
        [KeyLayer(name: Self.layer, bindings: rows)]
    }

    /// `holder` gives its key up on Work's page to the row `taker`.
    private func evicted(
        base: [KeyBinding],
        own: [String: [KeyBinding]] = [:],
        holder: Int,
        taker: Int,
        leaves: Bool = false,
        pick: RuleReach? = nil,
        removed: [String: [String]] = [:]
    ) throws -> [String: String] {
        let desk = KeyDesk(
            base: layers(base),
            overrides: ["Work", "Home", "Travel"].map { name in
                (
                    name,
                    KeyLayerOverride(
                        layers: own[name].map(layers) ?? [],
                        removed: [Self.layer: removed[name] ?? []]
                    )
                )
            }
        )
        var page = desk.page("Work", isLoaded: true)
        let rows = page.layers[0].bindings
        let chord = rows[holder].combo
        page.released = [rows[holder].id]
        page.edit(rows[holder].id) { $0.combo = "" }
        page.edit(rows[taker].id) { $0.combo = chord }
        page.picks[rows[taker].id] = pick
        if leaves { page.drop(rows[holder].id) }
        var snapshot = desk.snapshot
        snapshot.encodeKeys(page)
        let standing = snapshot.keyReach.rows[rows[taker].id]
        let found = try #require(standing).evicted
        return found.mapValues { row in
            row.binding.steps?.first?.lua ?? row.binding.lua
        }
    }

    @Test("a shared row takes it from everyone", arguments: [true, false])
    func shared(leaves: Bool) throws {
        let found = try evicted(
            base: [row("alt+s", "safari()"), row("alt+m", "mail()")],
            holder: 0,
            taker: 1,
            leaves: leaves,
            removed: ["Home": ["alt+m"]]
        )
        // Home leaves the taking row out, and loses the old one (#4392).
        #expect(found == ["Home": "safari()", "Travel": "safari()"])
    }

    @Test("a row two profiles have takes it from the other one")
    func ownedByTwo() throws {
        let mine = row("alt+m", "mine()")
        let found = try evicted(
            base: [row("alt+s", "safari()")],
            own: ["Work": [mine], "Home": [mine]],
            holder: 0,
            taker: 1
        )
        #expect(found == ["Home": "safari()"])
    }

    /// The tick was made while the row was on a key nobody used.
    @Test("a ticked row takes it from the ticked profile")
    func tickedBefore() throws {
        let found = try evicted(
            base: [row("alt+s", "safari()")],
            own: ["Work": [row("alt+m", "mine()")]],
            holder: 0,
            taker: 1,
            pick: .listed(["Work", "Home"])
        )
        #expect(found == ["Home": "safari()"])
    }

    @Test("a row of this page alone takes nothing from others")
    func ownRow() throws {
        let found = try evicted(
            base: [row("alt+s", "safari()")],
            own: ["Work": [row("alt+m", "mine()")]],
            holder: 0,
            taker: 1
        )
        #expect(found.isEmpty)
    }

    @Test("two sequences on one leader are two actions")
    func sequences() throws {
        let found = try evicted(
            base: [sequence("alt+k", "one()"), sequence("alt+j", "two()")],
            holder: 0,
            taker: 1
        )
        #expect(found == ["Home": "one()", "Travel": "one()"])
    }

    /// Work and Home cover the shared row with one of their own.
    @Test("each profile is told what it loses itself")
    func eachItsOwn() throws {
        let notes = row("alt+s", "notes()")
        let found = try evicted(
            base: [row("alt+m", "mail()"), row("alt+s", "safari()")],
            own: ["Work": [notes], "Home": [notes]],
            holder: 1,
            taker: 0
        )
        #expect(found == ["Home": "notes()", "Travel": "safari()"])
    }

    /// A sequence has no key but its leader, so the row tells it (#4401).
    @Test(
        "a sequence given up, then edited for everyone, is not named",
        arguments: [
            RuleReach.shared(joining: ["Home", "Travel"]),
            .listed(["Work", "Home", "Travel"]),
        ]
    )
    func editedSequence(_ pick: RuleReach) throws {
        let desk = KeyDesk(
            base: layers([
                sequence("alt+k", "one()"), sequence("alt+j", "two()"),
            ]),
            overrides: [("Work", nil), ("Home", nil), ("Travel", nil)]
        )
        var page = desk.page("Work")
        let rows = page.layers[0].bindings
        page.released = [rows[0].id]
        page.edit(rows[1].id) { $0.combo = "alt+k" }
        page.edit(rows[0].id) {
            $0.combo = "alt+f"
            $0.steps = [row("a", "three()")]
        }
        page.picks[rows[0].id] = pick
        var snapshot = desk.snapshot
        snapshot.encodeKeys(page)
        let taker = try #require(snapshot.keyReach.rows[rows[1].id])
        #expect(taker.evicted.isEmpty)
    }
}
