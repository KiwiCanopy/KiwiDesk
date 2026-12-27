import Foundation
import Testing

@testable import KiwiDeskCore

/// A left-out mark names a row, so it goes where the row goes, and what
/// the other profiles are given does not hang on the page's order
/// (#4312).
@Suite("Left-out marks and the other profiles (#4312)")
struct KeyRowMarkTests {
    private static let layer = KeyLayer.defaultName

    private func desk(
        _ base: [(chord: String, lua: String)],
        home: [(chord: String, lua: String)] = [],
        leavingOut: [String] = []
    ) -> KeyDesk {
        KeyDesk(
            base: KeyDesk.layers(base),
            overrides: [
                ("Work", nil),
                (
                    "Home",
                    KeyLayerOverride(
                        layers: home.isEmpty ? [] : KeyDesk.layers(home),
                        removed: [Self.layer: leavingOut]
                    )
                ),
            ]
        )
    }

    /// Edits rows of `profile`'s page, each named by action and chord.
    private func edit(
        _ desk: inout KeyDesk,
        _ profile: String,
        isLoaded: Bool = true,
        _ edits: [(lua: String, chord: String, to: String)]
    ) throws {
        var page = desk.page(profile, isLoaded: isLoaded)
        let ids = try edits.map { try #require(page.id($0.lua, $0.chord)) }
        for (id, one) in zip(ids, edits) {
            page.edit(id) { $0.combo = one.to }
        }
        desk.save(page)
    }

    @Test(
        "a mark outlives an own key put on its chord",
        arguments: [true, false]
    )
    func markUnderAnOwnRow(_ isLoaded: Bool) throws {
        var desk = desk(
            [("alt+j", "a()"), ("alt+k", "b()")],
            home: [("alt+j", "c()")],
            leavingOut: ["alt+j"]
        )
        // Another edit on Home's own page first.
        var page = desk.page("Home", isLoaded: isLoaded)
        page.add(KeyBinding(combo: "alt+x", lua: "d()"), to: Self.layer)
        desk.save(page)
        try edit(&desk, "Work", [("a()", "alt+j", "alt+m")])
        #expect(desk.chords("a()", "Work") == ["alt+m"])
        #expect(desk.chords("a()", "Home").isEmpty)
        #expect(desk.chords("c()", "Home") == ["alt+j"])
    }

    @Test("a key removed here stays out, its chord given to another")
    func removedThenCovered() throws {
        var desk = desk([("alt+j", "a()")])
        var page = desk.page("Home", isLoaded: false)
        page.drop(try #require(page.id("a()", "alt+j")), .here)
        page.add(KeyBinding(combo: "alt+j", lua: "c()"), to: Self.layer)
        desk.save(page)
        try edit(&desk, "Work", [("a()", "alt+j", "alt+m")])
        #expect(desk.runs("Home") == ["alt+j c()"])
    }

    @Test("a mark moves in the file though own keys hide the move")
    func markMovesUnderOwnRows() throws {
        var desk = desk(
            [("alt+j", "a()"), ("alt+k", "b()")],
            home: [("alt+j", "c()"), ("alt+k", "d()")],
            leavingOut: ["alt+j"]
        )
        try edit(
            &desk,
            "Work",
            [("a()", "alt+j", "alt+k"), ("b()", "alt+k", "alt+j")]
        )
        #expect(desk.file("Home").contains("-alt+k a()"))
        try edit(&desk, "Work", [("a()", "alt+k", "alt+m")])
        try edit(&desk, "Work", [("b()", "alt+j", "alt+l")])
        #expect(desk.chords("a()", "Home").isEmpty)
        #expect(desk.chords("b()", "Home") == ["alt+l"])
    }

    @Test("a mark follows a shared key moved with no profile's page")
    func markWithNoPage() {
        let desk = desk(
            [("alt+j", "a()"), ("alt+l", "a()")],
            leavingOut: ["alt+j"]
        )
        var snapshot = desk.snapshot
        let opened = desk.base
        var layers = opened
        layers[0].bindings[0].combo = "alt+m"
        snapshot.encodeSharedKeys(layers, opened: opened)
        #expect(snapshot.keyBase == layers)
        #expect(snapshot.keyOverrideMoved("Home"))
        #expect(!snapshot.keyOverrideMoved("Work"))
        #expect(
            snapshot.keyOverride(for: "Home")?.removed
                == [Self.layer: ["alt+m"]]
        )
        // A key deleted there takes its mark along.
        layers[0].bindings.removeFirst()
        var other = desk.snapshot
        other.encodeSharedKeys(layers, opened: opened)
        #expect(other.keyOverrideMoved("Home"))
        #expect(other.keyOverride(for: "Home") == nil)
    }

    @Test("a mark follows its layer renamed with no profile's page")
    func markThroughALayer() {
        let nav = KeyLayer(
            name: "nav",
            bindings: [KeyBinding(combo: "h", lua: "a()")]
        )
        let base = KeyDesk.layers([("alt+j", "b()")]) + [nav]
        let over = KeyLayerOverride(removed: ["nav": ["h"]])
        let desk = KeyDesk(base: base, overrides: [("Home", over)])
        var renamed = desk.snapshot
        var layers = base
        layers[1].name = "nav2"
        renamed.encodeSharedKeys(layers, opened: base)
        #expect(renamed.keyOverrideMoved("Home"))
        #expect(
            renamed.keyOverride(for: "Home")?.removed == ["nav2": ["h"]]
        )
        var deleted = desk.snapshot
        deleted.encodeSharedKeys([base[0]], opened: base)
        #expect(deleted.keyOverrideMoved("Home"))
        #expect(deleted.keyOverride(for: "Home") == nil)
    }

    // MARK: The other profiles, whole

    private func sequence(_ chord: String) -> KeyBinding {
        .sequence(
            combo: chord,
            label: "S",
            steps: [KeyBinding(combo: "h", lua: "s()")]
        )
    }

    @Test(
        "a key and a sequence trade places in every profile given both",
        arguments: [false, true]
    )
    func tradeWithASequence(_ isReversed: Bool) throws {
        let rows = [KeyBinding(combo: "alt+j", lua: "a()"), sequence("alt+k")]
        let over = KeyLayerOverride(
            layers: [KeyLayer(name: Self.layer, bindings: rows)]
        )
        var desk = KeyDesk(
            base: [KeyLayer(name: Self.layer, bindings: [])],
            overrides: [("Work", over), ("Home", over)]
        )
        var page = desk.page("Work")
        let ids = page.layers[0].bindings.map(\.id)
        page.edit(ids[0]) { $0.combo = "alt+k" }
        page.edit(ids[1]) { $0.combo = "alt+j" }
        if isReversed { page.layers[0].bindings.reverse() }
        desk.save(page)
        for name in ["Work", "Home"] {
            let now = desk.layers(name)[0].bindings
            #expect(now.count == 2, "\(name)")
            #expect(now.first { $0.combo == "alt+j" }?.isSequence == true)
            #expect(now.first { $0.combo == "alt+k" }?.lua == "a()")
        }
    }

    @Test("a tick a staying sequence refuses takes nothing")
    func refusedTickTakesNothing() throws {
        var desk = KeyDesk(
            base: [KeyLayer(name: Self.layer, bindings: [])],
            overrides: [
                ("Work", nil),
                (
                    "Home",
                    KeyLayerOverride(
                        layers: [
                            KeyLayer(
                                name: Self.layer,
                                bindings: [
                                    KeyBinding(combo: "alt+h", lua: "a()"),
                                    sequence("alt+k"),
                                ]
                            )
                        ]
                    )
                ),
            ]
        )
        var page = desk.page("Work")
        let row = KeyBinding(combo: "alt+k", lua: "a()")
        page.add(row, to: Self.layer)
        page.picks[row.id] = .listed(["Work", "Home"])
        desk.save(page)
        #expect(desk.chords("a()", "Work") == ["alt+k"])
        #expect(desk.chords("a()", "Home") == ["alt+h"])
        #expect(desk.layers("Home").flatMap(\.sequences).count == 1)
    }

    @Test("no key takes the chord a refused one stays on")
    func refusedKeyKeepsItsChord() throws {
        func over(_ more: [KeyBinding]) -> KeyLayerOverride {
            let rows = [
                KeyBinding(combo: "alt+j", lua: "a()"),
                KeyBinding(combo: "alt+l", lua: "b()"),
            ]
            return KeyLayerOverride(
                layers: [KeyLayer(name: Self.layer, bindings: rows + more)]
            )
        }
        var desk = KeyDesk(
            base: [KeyLayer(name: Self.layer, bindings: [])],
            overrides: [
                ("Work", over([])), ("Home", over([sequence("alt+k")])),
            ]
        )
        try edit(
            &desk,
            "Work",
            [("a()", "alt+j", "alt+k"), ("b()", "alt+l", "alt+j")]
        )
        #expect(desk.runs("Work") == ["alt+k a()", "alt+j b()"])
        #expect(desk.chords("a()", "Home") == ["alt+j"])
        #expect(desk.chords("b()", "Home") == ["alt+l"])
    }

    @Test("a chord one listed key leaves goes to the next")
    func chordFreedAndTaken() throws {
        var desk = desk([("alt+j", "a()")])
        var page = desk.page("Work")
        let id = try #require(page.id("a()", "alt+j"))
        page.edit(id) { $0.combo = "alt+k" }
        let row = KeyBinding(combo: "alt+j", lua: "a()")
        page.add(row, to: Self.layer)
        for id in [id, row.id] { page.picks[id] = .listed(["Work", "Home"]) }
        desk.save(page)
        #expect(desk.chords("a()", "Work") == ["alt+j", "alt+k"])
        #expect(desk.chords("a()", "Home") == ["alt+j", "alt+k"])
    }

    /// Work's own key moves off a shared one it covered, which is the
    /// very key it is given: it has that one, and keeps the others.
    @Test("a key uncovered by a move counts as held")
    func uncoveredIsHeld() throws {
        let own = KeyLayerOverride(
            layers: KeyDesk.layers([("alt+m", "b()")])
        )
        var desk = KeyDesk(
            base: KeyDesk.layers([
                ("alt+j", "a()"), ("alt+l", "a()"), ("alt+m", "a()"),
            ]),
            overrides: [("Work", own), ("Home", own)]
        )
        var page = desk.page("Home", isLoaded: false)
        let given = try #require(page.id("a()", "alt+j"))
        let moved = try #require(page.id("b()", "alt+m"))
        page.edit(given) { $0.combo = "alt+m" }
        page.edit(moved) { $0.combo = "alt+k" }
        page.picks[given] = .listed(["Work", "Home"])
        desk.save(page)
        #expect(desk.chords("a()", "Work") == ["alt+l", "alt+m"])
        #expect(desk.chords("b()", "Work") == ["alt+k"])
    }

    @Test("a profile keeps its own words through another page's edit")
    func twinKeepsItsWords() throws {
        func own(_ words: String) -> KeyLayerOverride {
            KeyLayerOverride(
                layers: [
                    KeyLayer(
                        name: Self.layer,
                        bindings: [
                            KeyBinding(combo: "alt+j", lua: "a()", desc: words)
                        ]
                    )
                ]
            )
        }
        var desk = KeyDesk(
            base: [KeyLayer(name: Self.layer, bindings: [])],
            overrides: [("Work", own("Work's")), ("Home", own("Home's"))]
        )
        try edit(&desk, "Work", [("a()", "alt+j", "alt+k")])
        let row = try #require(desk.layers("Home")[0].bindings.first)
        #expect(row.combo == "alt+k")
        #expect(row.desc == "Home's")
    }

    @Test("two page rows never stand for one row of the files")
    func oneRowEach() throws {
        let desk = desk([("alt+m", "a()")])
        let file = try #require(desk.snapshot.keyLayers.shared.first)
        // An outside write moved the opened row to ⌥M under a draft
        // that had moved it too, and put the files' row beside it.
        var page = desk.page("Work")
        let id = try #require(page.id("a()", "alt+m"))
        page.edit(id) { $0.combo = "alt+x" }
        page.add(file.binding, to: Self.layer)
        let link = desk.snapshot.keyPageLink(page)
        #expect(link.rows.compactMap(\.sharedID) == [file.id])
        var saved = desk
        saved.save(page)
        #expect(saved.chords("a()", nil) == ["alt+x", "alt+m"])
    }
}
