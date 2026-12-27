import Foundation
import Testing

@testable import KiwiDeskCore

/// A profile's own key can cover the very shared key it is given. Once
/// the own one moves off, the profile has that key (#4312).
@Suite("A key given under an own one that moves (#4312)")
struct KeyRowUncoveredTests {
    private static let layer = KeyLayer.defaultName

    /// Home gives Work `a()` on ⌥M and moves the `b()` both have there
    /// to ⌥K, on a page without the shared ⌥L.
    private func moveOffTheGivenKey(
        _ base: [(chord: String, lua: String)],
        work: [KeyBinding] = []
    ) throws -> KeyDesk {
        var layers = KeyDesk.layers([("alt+m", "b()")])
        let home = KeyLayerOverride(
            layers: layers,
            removed: [Self.layer: ["alt+l"]]
        )
        layers[0].bindings += work
        var desk = KeyDesk(
            base: KeyDesk.layers(base),
            overrides: [
                ("Work", KeyLayerOverride(layers: layers)), ("Home", home),
            ]
        )
        var page = desk.page("Home", isLoaded: false)
        let given = try #require(page.id("a()", "alt+j"))
        let moved = try #require(page.id("b()", "alt+m"))
        page.edit(given) { $0.combo = "alt+m" }
        page.edit(moved) { $0.combo = "alt+k" }
        page.picks[given] = .listed(["Work", "Home"])
        desk.save(page)
        return desk
    }

    @Test("a key uncovered by a move counts as held")
    func uncoveredIsHeld() throws {
        let desk = try moveOffTheGivenKey([
            ("alt+j", "a()"), ("alt+l", "a()"), ("alt+m", "a()"),
        ])
        #expect(desk.chords("a()", "Work") == ["alt+l", "alt+m"])
        #expect(desk.chords("b()", "Work") == ["alt+k"])
    }

    /// The move is refused, so the key under it stays covered.
    @Test("a key a refused move would uncover is refused too")
    func refusedMoveUncoversNothing() throws {
        let sequence = KeyBinding.sequence(
            combo: "alt+k",
            label: "K",
            steps: [KeyBinding(combo: "h", lua: "c()")]
        )
        let desk = try moveOffTheGivenKey(
            [("alt+j", "a()"), ("alt+m", "a()")],
            work: [sequence]
        )
        #expect(desk.chords("a()", "Work") == ["alt+j"])
        #expect(desk.chords("b()", "Work") == ["alt+m"])
        #expect(desk.layers("Work").flatMap(\.sequences) == [sequence])
        #expect(desk.chords("a()", "Home") == ["alt+m"])
    }
}
