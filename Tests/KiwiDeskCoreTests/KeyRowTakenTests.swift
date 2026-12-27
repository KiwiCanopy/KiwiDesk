import Foundation
import Testing

@testable import KiwiDeskCore

/// Replace empties the row that held a chord. The shared one goes from
/// every profile only where a shared row took its place (#4382).
@Suite("A chord Replace takes from a row (#4382)")
struct KeyRowTakenTests {
    private static let safari = "safari()"
    private static let mine = "mine()"

    private func own(_ rows: [(chord: String, lua: String)])
        -> KeyLayerOverride
    {
        KeyLayerOverride(layers: KeyDesk.layers(rows))
    }

    /// ⌥S runs Safari everywhere; Work has a row of its own on ⌥M.
    private var desk: KeyDesk {
        KeyDesk(
            base: KeyDesk.layers([("alt+s", Self.safari)]),
            overrides: [
                ("Work", own([("alt+m", Self.mine)])),
                ("Home", nil),
                ("Travel", nil),
            ]
        )
    }

    /// Replace on the row of `mine`, on Work's page.
    private func replaced(
        _ start: KeyDesk,
        isLoaded: Bool = true,
        chord: String = "alt+s",
        pick: RuleReach? = nil,
        emptied: RuleReach? = nil
    ) throws -> KeyDesk {
        var desk = start
        var page = desk.page("Work", isLoaded: isLoaded)
        let holder = try #require(page.id(Self.safari, "alt+s"))
        let taker = try #require(page.id(Self.mine, "alt+m"))
        page.edit(holder) { $0.combo = "" }
        page.edit(taker) { $0.combo = chord }
        page.picks[taker] = pick
        page.picks[holder] = emptied
        desk.save(page)
        return desk
    }

    @Test("an own row takes it here alone", arguments: [true, false])
    func ownRowTakes(_ isLoaded: Bool) throws {
        let desk = try replaced(self.desk, isLoaded: isLoaded)
        #expect(desk.runs(nil) == ["alt+s safari()"])
        #expect(desk.runs("Work") == ["alt+s mine()", " safari()"])
        #expect(desk.runs("Home") == ["alt+s safari()"])
        // The page opens on what was saved.
        var snapshot = desk.snapshot
        snapshot.encodeKeys(desk.page("Work", isLoaded: isLoaded))
        #expect(!snapshot.keyBaseMoved)
        #expect(!snapshot.keyOverrideMoved("Home"))
    }

    @Test("the chord is read, not its spelling")
    func otherSpelling() throws {
        let desk = try replaced(self.desk, chord: "option+s")
        #expect(desk.runs("Home") == ["alt+s safari()"])
        #expect(desk.runs("Work") == ["option+s mine()", " safari()"])
    }

    @Test("a new row on a stored page takes it there alone")
    func newRowOnAStoredPage() throws {
        var desk = desk
        var page = desk.page("Work", isLoaded: false)
        let holder = try #require(page.id(Self.safari, "alt+s"))
        page.edit(holder) { $0.combo = "" }
        page.add(
            KeyBinding(combo: "alt+s", lua: "new()"),
            to: KeyLayer.defaultName
        )
        desk.save(page)
        #expect(desk.runs("Home") == ["alt+s safari()"])
        #expect(desk.chords("new()", "Work") == ["alt+s"])
    }

    @Test("a row ticked for some profiles takes it in those")
    func listedRowTakes() throws {
        let desk = try replaced(self.desk, pick: .listed(["Work", "Home"]))
        #expect(desk.chords(Self.mine, "Home") == ["alt+s"])
        #expect(desk.chords(Self.safari, "Home").isEmpty)
        #expect(desk.runs("Travel") == ["alt+s safari()"])
        #expect(desk.runs(nil) == ["alt+s safari()"])
    }

    @Test("a shared row takes it everywhere")
    func sharedRowTakes() throws {
        let desk = try replaced(self.desk, pick: .shared(joining: []))
        #expect(desk.chords(Self.mine, "Home") == ["alt+s"])
        #expect(desk.chords(Self.safari, "Home") == [""])
    }

    @Test("a pick on the emptied row wins")
    func pickWins() throws {
        let desk = try replaced(self.desk, emptied: .shared(joining: []))
        #expect(desk.chords(Self.safari, "Home") == [""])
    }

    @Test("a row several profiles own stays in the others")
    func rowOfSeveralProfiles() throws {
        let start = KeyDesk(
            base: KeyDesk.layers([]),
            overrides: [
                ("Work", own([("alt+m", Self.mine), ("alt+s", Self.safari)])),
                ("Home", own([("alt+s", Self.safari)])),
                ("Travel", nil),
            ]
        )
        let desk = try replaced(start)
        #expect(desk.runs("Home") == ["alt+s safari()"])
        #expect(desk.runs("Work") == ["alt+s mine()", " safari()"])
    }

    @Test("a chord cleared, not taken, goes as its row does")
    func clearedAlone() throws {
        var desk = desk
        var page = desk.page("Work")
        page.edit(try #require(page.id(Self.safari, "alt+s"))) {
            $0.combo = ""
        }
        desk.save(page)
        #expect(desk.runs("Home") == [" safari()"])
    }
}
