import Foundation
import Testing

@testable import KiwiDeskCore

/// Whom a Space's rename on one page reaches in the shortcut files
/// (#4441): the profiles that no longer have the old name.
@Suite("a rename reaches the profiles without the old name (#4441)")
struct KeyRowRenamedTests {
    private static func focus(_ space: String) -> String {
        "KiwiDesk.focus_space(\"\(space)\")"
    }

    /// Work and Home share a key for Space 5; each has the Spaces named.
    private func desk(
        work: Set<SpaceID> = ["5"],
        home: Set<SpaceID> = ["5"],
        shared: [(chord: String, lua: String)] = [
            ("ctrl+alt+5", focus("5"))
        ],
        own: [(chord: String, lua: String)] = []
    ) -> KeyDesk {
        KeyDesk(
            base: KeyDesk.layers(shared),
            overrides: [
                ("Work", nil),
                (
                    "Home",
                    own.isEmpty
                        ? nil : KeyLayerOverride(layers: KeyDesk.layers(own))
                ),
            ],
            names: [
                "Work": ProfileNames(spaces: work, lineups: []),
                "Home": ProfileNames(spaces: home, lineups: []),
            ]
        )
    }

    /// Work's page with `names` renamed on it, saved.
    @discardableResult
    private func rename(
        _ names: [SpaceID: SpaceID],
        in desk: inout KeyDesk,
        unreadable: Bool = false,
        _ change: (inout KeyPageDraft) -> Void = { _ in }
    ) -> RuleReachSnapshot {
        var page = desk.page("Work")
        var config = GuiConfig()
        config.spaces = names.keys.sorted { $0.raw < $1.raw }
        config.layers = page.layers
        let renames = PageRenames(spaces: names)
        page.layers = config.replaying(renames).layers
        page.renames = desk.snapshot.renameReach(renames, editing: "Work")
        change(&page)
        return desk.save(page)
    }

    @Test("another profile with the Space keeps the shared key")
    func holderKeepsTheKey() {
        var desk = desk()
        rename(["5": "Five"], in: &desk)
        #expect(desk.runs("Work") == ["ctrl+alt+5 \(Self.focus("Five"))"])
        #expect(desk.runs("Home") == ["ctrl+alt+5 \(Self.focus("5"))"])
        #expect(desk.runs(nil) == ["ctrl+alt+5 \(Self.focus("5"))"])
    }

    @Test("a shared key follows where no other profile has the Space")
    func sharedFollows() {
        var desk = desk(home: ["1"])
        rename(["5": "Five"], in: &desk)
        #expect(desk.runs(nil) == ["ctrl+alt+5 \(Self.focus("Five"))"])
        #expect(desk.file("Work").isEmpty)
    }

    @Test("the last profile to rename takes the shared key along")
    func lastRenameTakesIt() {
        var desk = desk()
        rename(["5": "Five"], in: &desk)
        desk.names["Work"] = ProfileNames(spaces: ["Five"], lineups: [])
        var page = desk.page("Home")
        let renames = PageRenames(spaces: ["5": "Five"])
        var config = GuiConfig()
        config.spaces = ["5"]
        config.layers = page.layers
        page.layers = config.replaying(renames).layers
        page.renames = desk.snapshot.renameReach(renames, editing: "Home")
        desk.save(page)
        #expect(desk.runs(nil) == ["ctrl+alt+5 \(Self.focus("Five"))"])
        #expect(desk.runs("Work") == ["ctrl+alt+5 \(Self.focus("Five"))"])
    }

    @Test("two Spaces that trade names trade keys here alone")
    func swapStaysHere() {
        let rows = [
            ("ctrl+alt+5", Self.focus("5")), ("ctrl+alt+6", Self.focus("6")),
        ]
        var desk = desk(work: ["5", "6"], home: ["5", "6"], shared: rows)
        rename(["5": "6", "6": "5"], in: &desk)
        #expect(desk.chords(Self.focus("6"), "Work") == ["ctrl+alt+5"])
        #expect(desk.chords(Self.focus("5"), "Work") == ["ctrl+alt+6"])
        #expect(desk.chords(Self.focus("5"), "Home") == ["ctrl+alt+5"])
        #expect(desk.chords(Self.focus("6"), "Home") == ["ctrl+alt+6"])
    }

    @Test("a tick wins over the rename's own reach")
    func tickWins() throws {
        var desk = desk()
        rename(["5": "Five"], in: &desk) { page in
            let id = page.id(Self.focus("Five"), "ctrl+alt+5")
            if let id { page.picks[id] = .shared(joining: []) }
        }
        #expect(desk.runs(nil) == ["ctrl+alt+5 \(Self.focus("Five"))"])
        #expect(desk.runs("Home") == ["ctrl+alt+5 \(Self.focus("Five"))"])
    }

    @Test("a row edited past the rename reaches as before")
    func handEditStaysShared() {
        var desk = desk()
        rename(["5": "Five"], in: &desk) { page in
            guard let id = page.id(Self.focus("Five"), "ctrl+alt+5")
            else { return }
            page.edit(id) { $0.lua = "quit()" }
        }
        #expect(desk.runs("Home") == ["ctrl+alt+5 quit()"])
    }

    @Test("a profile with its own key for the new name gets no second")
    func noSecondKey() {
        var desk = desk(
            home: ["Five"],
            own: [("ctrl+alt+f", Self.focus("Five"))]
        )
        rename(["5": "Five"], in: &desk)
        #expect(desk.runs(nil) == ["ctrl+alt+5 \(Self.focus("Five"))"])
        #expect(desk.chords(Self.focus("Five"), "Home") == ["ctrl+alt+f"])
    }

    @Test("a key two profiles own follows in the one without the Space")
    func ownTwinFollows() {
        func twins(_ home: Set<SpaceID>) -> KeyDesk {
            var desk = KeyDesk(
                base: KeyDesk.layers([]),
                overrides: ["Work", "Home"].map {
                    (
                        $0,
                        KeyLayerOverride(
                            layers: KeyDesk.layers([
                                ("ctrl+alt+5", Self.focus("5"))
                            ])
                        )
                    )
                },
                names: [
                    "Work": ProfileNames(spaces: ["5"], lineups: []),
                    "Home": ProfileNames(spaces: home, lineups: []),
                ]
            )
            rename(["5": "Five"], in: &desk)
            return desk
        }
        #expect(
            twins(["1"]).runs("Home") == ["ctrl+alt+5 \(Self.focus("Five"))"]
        )
        #expect(
            twins(["5"]).runs("Home") == ["ctrl+alt+5 \(Self.focus("5"))"]
        )
    }

    /// The rename drops a row a deleted Space of the new name left.
    @Test(
        "the row a rename pushes out stays for a profile with the Space",
        arguments: [true, false]
    )
    func pushedOutRowStays(_ isHeld: Bool) {
        let rows = [
            ("ctrl+alt+5", Self.focus("5")),
            ("ctrl+alt+f", Self.focus("Five")),
        ]
        var desk = desk(home: isHeld ? ["Five"] : ["1"], shared: rows)
        for at in desk.base[0].bindings.indices {
            desk.base[0].bindings[at].kind = .navigation
        }
        rename(["5": "Five"], in: &desk)
        #expect(desk.chords(Self.focus("Five"), "Work") == ["ctrl+alt+5"])
        // Never both: a held key is the one it has.
        #expect(
            desk.chords(Self.focus("Five"), "Home")
                == [isHeld ? "ctrl+alt+f" : "ctrl+alt+5"]
        )
    }

    @Test("a shared key for the new name is a profile's one key too")
    func sharedKeyCounts() {
        let rows = [
            ("ctrl+alt+5", Self.focus("5")), ("ctrl+alt+6", Self.focus("6")),
        ]
        var desk = desk(work: ["5", "6"], home: ["6"], shared: rows)
        rename(["5": "6", "6": "5"], in: &desk)
        #expect(desk.chords(Self.focus("6"), "Work") == ["ctrl+alt+5"])
        #expect(desk.chords(Self.focus("5"), "Work") == ["ctrl+alt+6"])
        #expect(desk.chords(Self.focus("6"), "Home") == ["ctrl+alt+6"])
    }

    @Test("two shared keys of one action both follow")
    func bothKeysFollow() {
        let rows = [
            ("ctrl+alt+5", Self.focus("5")), ("ctrl+alt+f", Self.focus("5")),
        ]
        var desk = desk(home: ["1"], shared: rows)
        rename(["5": "Five"], in: &desk)
        for name in ["Work", "Home"] {
            #expect(
                desk.chords(Self.focus("Five"), name)
                    == ["ctrl+alt+5", "ctrl+alt+f"],
                "\(name)"
            )
        }
    }

    @Test("a binding without a key is renamed where it is")
    func keylessFollows() {
        var desk = desk(shared: [("", Self.focus("5"))])
        rename(["5": "Five"], in: &desk)
        #expect(desk.runs("Work") == [" \(Self.focus("Five"))"])
        #expect(desk.runs(nil) == [" \(Self.focus("Five"))"])
    }

    /// The same row whose key × took: Home keeps the key it has.
    @Test("a renamed row that gives up its key gives up this page's")
    func clearedAfterRename() {
        var desk = desk()
        rename(["5": "Five"], in: &desk) { page in
            guard let id = page.id(Self.focus("Five"), "ctrl+alt+5")
            else { return }
            page.edit(id) { $0.combo = "" }
        }
        #expect(desk.runs("Home") == ["ctrl+alt+5 \(Self.focus("5"))"])
    }

    @Test("a key sequence follows its rows")
    func sequenceStaysHere() throws {
        func tree(_ space: String) -> KeyBinding {
            KeyBinding(
                combo: "ctrl+alt+g",
                steps: [
                    KeyBinding(combo: "f", lua: Self.focus(space)),
                    KeyBinding(combo: "q", lua: "quit()"),
                ]
            )
        }
        var desk = desk(shared: [])
        desk.base[0].bindings = [tree("5")]
        rename(["5": "Five"], in: &desk)
        func ends(_ profile: String) -> [String] {
            desk.layers(profile).flatMap(\.actionBindings).map(\.lua)
        }
        #expect(ends("Work") == [Self.focus("Five"), "quit()"])
        #expect(ends("Home") == [Self.focus("5"), "quit()"])
    }
}

/// The renames themselves, and whom one reaches.
@Suite("a rename's names and holders (#4441, #4442)")
struct RenameReachTests {
    @Test("two names trade places in one pass")
    func swapInOnePass() {
        let names = PageRenames(
            spaces: ["5": "6", "6": "5"],
            lineups: ["Focus": "Deep", "Deep": "Focus"]
        )
        #expect(
            names.renamed("KiwiDesk.focus_space(\"5\")")
                == "KiwiDesk.focus_space(\"6\")"
        )
        #expect(
            names.renamed(LineupLuaArg.focus("Deep"))
                == LineupLuaArg.focus("Focus")
        )
    }

    @Test("a rename onto a taken name, and one waiting for it, stay out")
    func blockedPairsStayOut() {
        let names: [SpaceID: SpaceID] = ["A": "B", "B": "C", "D": "E"]
        #expect(
            PageRenames.replayable(names, among: ["A", "B", "C", "D"])
                == ["D": "E"]
        )
        #expect(
            PageRenames.replayable(names, among: ["A", "B", "D"]) == names
        )
    }

    @Test("two names onto one stay out")
    func collidingPairsStayOut() {
        let names: [SpaceID: SpaceID] = ["A": "X", "B": "X", "C": "D"]
        #expect(
            PageRenames.replayable(names, among: ["A", "B", "C"])
                == ["C": "D"]
        )
    }

    @Test("a page's renames follow each entry to its last name")
    func addFollows() {
        var names = PageRenames()
        names.add(space: "5", to: "Five")
        names.add(space: "Five", to: "V")
        #expect(names.spaces["5"] == "V")
        // Another Space on the name the first one's entries hold.
        names.add(space: "6", to: "V")
        #expect(names.spaces["5"] == "V" && names.spaces["6"] == "V")
        #expect(names.inverted.spaces == ["V": "5"])
        // A new Space under a name that is taken by a rename.
        names.add(space: "5", to: "New")
        #expect(names.spaces["5"] == "V")
        var back = PageRenames()
        back.add(lineup: "Focus", to: "Deep")
        back.add(lineup: "Deep", to: "Focus")
        #expect(back.isEmpty)
    }

    @Test("a Space that was not renamed explains nothing")
    func explainsNeedsBoth() {
        let reach = RenameReach(
            PageRenames(spaces: ["5": "Five"]),
            editing: "Work",
            spaceHolders: [:],
            lineupHolders: [:]
        )
        let none: SpaceID? = nil
        #expect(reach.explains(SpaceID("5"), SpaceID("Five")))
        #expect(!reach.explains(SpaceID("3"), none))
    }

    @Test("a profile that can't be read counts as having the old name")
    func unreadableHolds() {
        let reach = RenameReach(
            PageRenames(spaces: ["5": "Five"]),
            editing: "Work",
            spaceHolders: ["5": ["Broken"]],
            lineupHolders: [:]
        )
        let shared = RuleReach.shared(joining: [])
        #expect(reach.reach(shared, of: "5", as: "Five") == .listed(["Work"]))
        #expect(reach.reach(shared, of: "5", as: "3") == shared)
    }
}
