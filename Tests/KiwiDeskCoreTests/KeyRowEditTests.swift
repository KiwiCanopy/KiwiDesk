import Foundation
import Testing

@testable import KiwiDeskCore

/// Named edits of a page of shortcuts, read back from the files they
/// leave (#1393, #4312). `KeyReachModelTests` runs every kind; these
/// say in words what the important ones do.
@Suite("Edits of a page of shortcuts (#1393, #4312)")
struct KeyRowEditTests {
    /// ⌥J and ⌥L run `a()` everywhere. Own has a third key for it,
    /// Less leaves ⌥L out, Rival runs `b()` on ⌥J.
    private var desk: KeyDesk {
        KeyDesk(
            base: KeyDesk.layers([("alt+j", "a()"), ("alt+l", "a()")]),
            overrides: [
                ("Work", nil),
                ("Own", own([("alt+h", "a()")])),
                (
                    "Less",
                    KeyLayerOverride(
                        removed: [KeyLayer.defaultName: ["alt+l"]]
                    )
                ),
                ("Rival", own([("alt+j", "b()")])),
            ]
        )
    }

    private func own(_ rows: [(chord: String, lua: String)])
        -> KeyLayerOverride
    {
        KeyLayerOverride(layers: KeyDesk.layers(rows))
    }

    /// Edits the row of `lua` on `chord` of `profile`'s page and saves.
    private func after(
        _ profile: String,
        _ lua: String,
        _ chord: String,
        in start: KeyDesk? = nil,
        _ edit: (inout KeyPageDraft, UUID) -> Void
    ) throws -> KeyDesk {
        var desk = start ?? self.desk
        var page = desk.page(profile)
        edit(&page, try #require(page.id(lua, chord)))
        desk.save(page)
        return desk
    }

    /// Adds a row on `profile`'s page and saves.
    private func adding(
        _ row: KeyBinding,
        on profile: String = "Work",
        in start: KeyDesk? = nil,
        pick: RuleReach? = nil
    ) -> KeyDesk {
        var desk = start ?? self.desk
        var page = desk.page(profile)
        page.add(row, to: KeyLayer.defaultName)
        page.picks[row.id] = pick
        desk.save(page)
        return desk
    }

    @Test("each file reads as it was written")
    func startingPoint() {
        #expect(desk.chords("a()", "Work") == ["alt+j", "alt+l"])
        #expect(desk.chords("a()", "Own") == ["alt+j", "alt+l", "alt+h"])
        #expect(desk.chords("a()", "Less") == ["alt+j"])
        #expect(desk.chords("a()", "Rival") == ["alt+l"])
        #expect(desk.chords("a()", "No such") == ["alt+j", "alt+l"])
    }

    @Test("an unedited page writes nothing", arguments: ["Work", "Less"])
    func nothingEdited(_ profile: String) {
        var snapshot = desk.snapshot
        snapshot.encodeKeys(desk.page(profile))
        #expect(!snapshot.keyBaseMoved)
        for name in snapshot.keyLayers.profiles where name != profile {
            #expect(!snapshot.keyOverrideMoved(name), "\(name)")
        }
    }

    @Test("a removal here leaves that one key out", arguments: ["j", "l"])
    func removedHere(_ letter: String) throws {
        let gone = "alt+" + letter
        let desk = try after("Work", "a()", gone) { $0.drop($1, .here) }
        #expect(desk.chords("a()", nil) == ["alt+j", "alt+l"])
        #expect(
            desk.chords("a()", "Work")
                == Set(["alt+j", "alt+l"]).subtracting([gone])
        )
        #expect(desk.chords("a()", "Own") == ["alt+j", "alt+l", "alt+h"])
        #expect(desk.chords("a()", "Less") == ["alt+j"])
    }

    @Test("a removal everywhere takes that one key", arguments: ["j", "l"])
    func removedEverywhere(_ letter: String) throws {
        let gone = "alt+" + letter
        let kept = Set(["alt+j", "alt+l"]).subtracting([gone])
        let desk = try after("Work", "a()", gone) { $0.drop($1, .everywhere) }
        #expect(desk.chords("a()", nil) == kept)
        #expect(desk.chords("a()", "Work") == kept)
        #expect(desk.chords("a()", "Own") == kept.union(["alt+h"]))
        #expect(
            desk.chords("a()", "Less") == (gone == "alt+j" ? [] : ["alt+j"])
        )
        #expect(desk.chords("b()", "Rival") == ["alt+j"])
    }

    @Test("a profile's own key removed everywhere leaves the shared ones")
    func ownRemovedEverywhere() throws {
        let desk = try after("Own", "a()", "alt+h") {
            $0.drop($1, .everywhere)
        }
        #expect(desk.chords("a()", nil) == ["alt+j", "alt+l"])
        #expect(desk.chords("a()", "Own") == ["alt+j", "alt+l"])
    }

    @Test("a tick takes the chord from the profile's own row")
    func tickTakesTheChord() throws {
        let desk = try after("Work", "a()", "alt+j") {
            $0.picks[$1] = .shared(joining: ["Rival"])
        }
        #expect(desk.chords("a()", "Rival") == ["alt+j", "alt+l"])
        #expect(desk.chords("b()", "Rival").isEmpty)
        #expect(desk.chords("a()", "Less") == ["alt+j"])
    }

    @Test("a shared key moved keeps every profile's removal of it")
    func sharedMoveKeepsRemoval() throws {
        let desk = try after("Work", "a()", "alt+l") { page, id in
            page.edit(id) { $0.combo = "alt+y" }
        }
        #expect(desk.chords("a()", nil) == ["alt+j", "alt+y"])
        #expect(desk.chords("a()", "Less") == ["alt+j"])
        #expect(desk.chords("a()", "Own") == ["alt+j", "alt+y", "alt+h"])
    }

    @Test("a shared move onto a profile's own chord leaves its row")
    func moveOntoAnOwnRow() throws {
        let start = KeyDesk(
            base: KeyDesk.layers([("alt+t", "a()")]),
            overrides: [("Work", nil), ("Home", own([("alt+y", "b()")]))]
        )
        let moved = try after("Work", "a()", "alt+t", in: start) { page, id in
            page.edit(id) { $0.combo = "alt+y" }
        }
        #expect(moved.runs("Home") == ["alt+y b()"])
        // Covered, never left out: it is back once the key moves on.
        let on = try after("Work", "a()", "alt+y", in: moved) { page, id in
            page.edit(id) { $0.combo = "alt+k" }
        }
        #expect(on.runs("Home") == ["alt+y b()", "alt+k a()"])
    }

    @Test("a new shared key takes one chord of an action, not both")
    func baseTakeover() {
        let desk = adding(
            KeyBinding(combo: "alt+x", lua: "c()"),
            pick: .shared(joining: ["Own"])
        )
        #expect(desk.chords("a()", nil) == ["alt+j", "alt+l"])
        var page = desk.page("Work")
        page.drop(page.id("a()", "alt+l") ?? UUID())
        page.edit(page.id("c()", "alt+x") ?? UUID()) { $0.combo = "alt+l" }
        var next = desk
        next.save(page)
        #expect(next.runs(nil) == ["alt+j a()", "alt+l c()"])
        // Less left out the row that is gone, not the one there now.
        #expect(next.runs("Less") == ["alt+j a()", "alt+l c()"])
        #expect(next.chords("a()", "Own") == ["alt+j", "alt+h"])
    }

    @Test("two actions swapping chords keep a third one")
    func swapKeepsTheOther() throws {
        var desk = KeyDesk(
            base: KeyDesk.layers([
                ("alt+j", "a()"), ("alt+k", "b()"), ("alt+m", "b()"),
            ]),
            overrides: [("Work", nil), ("Home", nil)]
        )
        var page = desk.page("Home")
        let a = try #require(page.id("a()", "alt+j"))
        let b = try #require(page.id("b()", "alt+k"))
        page.edit(a) { $0.combo = "alt+k" }
        page.edit(b) { $0.combo = "alt+j" }
        desk.save(page)
        for name in ["Work", "Home", nil] {
            #expect(
                desk.runs(name) == ["alt+k a()", "alt+j b()", "alt+m b()"]
            )
        }
    }

    @Test("two profiles' own key moves in both, their other keys stay")
    func twinsKeepTheirOtherKeys() throws {
        let start = KeyDesk(
            base: [KeyLayer(name: KeyLayer.defaultName)],
            overrides: [
                ("Work", own([("alt+l", "a()"), ("alt+k", "a()")])),
                ("Home", own([("alt+l", "a()")])),
            ]
        )
        let desk = try after("Home", "a()", "alt+l", in: start) { page, id in
            page.edit(id) { $0.combo = "alt+m" }
        }
        #expect(desk.chords("a()", "Home") == ["alt+m"])
        #expect(desk.chords("a()", "Work") == ["alt+m", "alt+k"])
    }

    // MARK: Added rows

    @Test("a key added on a stored page is that profile's alone")
    func addedOnAStoredPage() {
        for name in ["Less", "Own", "Rival", "Work"] {
            var desk = desk
            var page = desk.page(name, isLoaded: false)
            page.add(
                KeyBinding(combo: "alt+n", lua: "a()"),
                to: KeyLayer.defaultName
            )
            desk.save(page)
            #expect(desk.chords("a()", nil) == ["alt+j", "alt+l"], "\(name)")
            #expect(desk.chords("a()", name).contains("alt+n"), "\(name)")
        }
    }

    @Test("an added key follows how the loaded page has its action")
    func addedOnTheLoadedPage() {
        let row = KeyBinding(combo: "alt+n", lua: "a()")
        #expect(adding(row).chords("a()", nil).contains("alt+n"))
        #expect(!adding(row, on: "Less").chords("a()", nil).contains("alt+n"))
        #expect(
            adding(row, on: "Less").chords("a()", "Less")
                == ["alt+j", "alt+n"]
        )
    }

    @Test("a row equal to one the profile left out is that row again")
    func addedAgain() {
        let desk = adding(
            KeyBinding(combo: "alt+l", lua: "a()"),
            on: "Less"
        )
        #expect(desk.overrides[2].override?.removed.isEmpty != false)
        #expect(desk.chords("a()", "Less") == ["alt+j", "alt+l"])
        #expect(desk.chords("a()", nil) == ["alt+j", "alt+l"])
    }

    // MARK: Another action, and words

    @Test("a mark names its row, whatever the row runs now")
    func reActionKeepsTheMark() throws {
        let desk = try after("Work", "a()", "alt+l") { page, id in
            page.edit(id) { $0.lua = "c()" }
        }
        #expect(desk.runs(nil) == ["alt+j a()", "alt+l c()"])
        #expect(desk.runs("Less") == ["alt+j a()"])
        #expect(desk.chords("c()", "Own") == ["alt+l"])
    }

    @Test("a new name on the loaded page is everyone's, a stored one's not")
    func words() throws {
        for isLoaded in [true, false] {
            var desk = desk
            var page = desk.page("Work", isLoaded: isLoaded)
            page.edit(try #require(page.id("a()", "alt+l"))) {
                $0.desc = "Mine"
            }
            desk.save(page)
            func words(_ name: String?) -> [String] {
                desk.layers(name).flatMap(\.bindings)
                    .filter { $0.combo == "alt+l" }.map(\.desc)
            }
            #expect(words(nil) == [isLoaded ? "Mine" : ""])
            #expect(words("Work") == ["Mine"])
            #expect(words("Own") == [isLoaded ? "Mine" : ""])
        }
    }

    // MARK: Layers

    /// The layer pass is the one decider of which layers exist (#2022).
    @Test("a page adds no layer to the base, and drops none")
    func layersAreThePasses() {
        var start = desk
        let gaming = KeyLayer(
            name: "Gaming",
            bindings: [KeyBinding(combo: "w", lua: "up()")]
        )
        start.base.append(gaming)
        var without = start.page("Work")
        without.layers.removeLast()
        var desk = start
        desk.save(without)
        #expect(desk.base.map(\.name) == [KeyLayer.defaultName, "Gaming"])
        #expect(desk.base.last?.bindings.map(\.lua) == ["up()"])

        var with = self.desk.page("Work")
        with.layers.append(gaming)
        desk = self.desk
        desk.save(with)
        #expect(desk.base.map(\.name) == [KeyLayer.defaultName])
    }
}
