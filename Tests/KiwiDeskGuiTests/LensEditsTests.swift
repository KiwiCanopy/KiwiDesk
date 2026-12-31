import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The lens draft's pure halves (#2103 rulings 39, 40): laying a
/// draft over a list keeps a session lens the draft never stored,
/// and a catalog rename lands every rename at once.
@Suite("Lens draft edits (#2103)")
struct LensEditsTests {
    private func named(_ name: String) -> VisionLens {
        VisionLens(name: name)
    }

    @Test("a draft laid over live keeps a session lens, in page order")
    func appliedKeepsSessionLenses() {
        var edits = LensEdits(stored: [named("Writing"), named("Mail")])
        edits.lenses[0].lens.name = "Draft"
        edits.deleted = ["Mail"]
        edits.lenses.remove(at: 1)
        edits.lenses.append(DraftLens(lens: named("New"), stored: nil))
        let live = [named("writing"), named("Mail"), named("Scratch")]
        #expect(
            edits.applied(to: live).map(\.name)
                == ["Draft", "Scratch", "New"]
        )
        let settled = [named("Writing"), named("Mail")]
        #expect(edits.applied(to: settled).map(\.name) == ["Draft", "New"])
    }

    @Test("a lens the draft left as stored keeps its live entry")
    func untouchedLensKeepsLive() {
        var redefined = named("Writing")
        redefined.keepFocus = false
        var edits = LensEdits(stored: [named("Writing"), named("Mail")])
        edits.lenses[1].lens.apps = ["test.kiwi.mail"]
        // A session redefined Writing and deleted Mail.
        let live = [redefined]
        let applied = edits.applied(to: live)
        #expect(applied.map(\.name) == ["Writing", "Mail"])
        #expect(applied.first?.keepFocus == false)
        // Left as stored, a session-deleted lens stays deleted.
        let untouched = LensEdits(stored: [named("Writing"), named("Mail")])
        #expect(untouched.applied(to: live).map(\.name) == ["Writing"])
    }

    @Test("a swap laid over a list merges nothing")
    func appliedSwap() {
        var writing = named("Writing")
        writing.apps = ["test.kiwi.notes"]
        var edits = LensEdits(stored: [writing, named("Reading")])
        edits.lenses[0].lens.name = "Reading"
        edits.lenses[1].lens.name = "Writing"
        let applied = edits.applied(to: edits.seed)
        #expect(applied.map(\.name) == ["Reading", "Writing"])
        #expect(applied.first?.apps == ["test.kiwi.notes"])
    }

    /// A keep of Mail under renames it does not touch.
    @Test(
        "a rebase keeps the draft's renames",
        arguments: [
            ["Writing": "Reading", "Reading": "Writing"],
            ["Writing": "Reading", "Reading": "Notes"],
        ]
    )
    func rebaseKeepsRenames(names: [String: String]) {
        let seed = [named("Writing"), named("Reading")]
        var edits = LensEdits(stored: seed)
        for at in edits.lenses.indices {
            edits.lenses[at].lens.name = names[seed[at].name] ?? ""
        }
        edits.reach = ["Reading": ["Work"]]
        let (next, moved, dropped) = edits.rebased(
            onto: seed + [named("Mail")]
        )
        #expect(next.renames == names)
        #expect(next.reach == ["Reading": ["Work"]])
        #expect(moved.isEmpty)
        #expect(dropped.isEmpty)
    }

    @Test("a rebase keeps a rename onto a deleted lens's name")
    func rebaseKeepsReusedName() {
        let seed = [named("Writing"), named("Reading")]
        var edits = LensEdits(stored: seed)
        edits.deleted = ["Reading"]
        edits.lenses.remove(at: 1)
        edits.lenses[0].lens.name = "Reading"
        let (next, moved, dropped) = edits.rebased(
            onto: seed + [named("Mail")]
        )
        #expect(next.current.map(\.name) == ["Reading", "Mail"])
        #expect(next.deleted == ["Reading"])
        #expect(moved.isEmpty)
        #expect(dropped.isEmpty)
    }

    @Test("a delete of a lens the store lost too is done")
    func rebaseDropsDoneDelete() {
        var edits = LensEdits(stored: [named("Writing"), named("Mail")])
        edits.deleted = ["Mail"]
        edits.lenses.remove(at: 1)
        let stored = [named("Writing")]
        let (next, _, _) = edits.rebased(onto: stored)
        #expect(next.deleted.isEmpty)
        #expect(next.isInert(over: stored))
    }

    /// Reading goes to the stored lens, so Writing has its name back,
    /// which a chain had given to Mail.
    @Test("a name the store took gives the draft's renames back")
    func rebaseGivesNamesBack() {
        let seed = [named("Writing"), named("Mail")]
        var edits = LensEdits(stored: seed)
        edits.lenses[0].lens.name = "Reading"
        edits.lenses[1].lens.name = "Writing"
        edits.reach = ["Reading": ["Work"], "Writing": ["Home"]]
        let (next, moved, dropped) = edits.rebased(
            onto: seed + [named("Reading")]
        )
        #expect(next.current.map(\.name) == ["Writing", "Mail", "Reading"])
        #expect(moved == ["Reading": "Writing", "Writing": "Mail"])
        #expect(dropped.isEmpty)
        #expect(next.reach == ["Writing": ["Work"], "Mail": ["Home"]])
    }

    @Test("a lens the store lost, or made too, names its chords' lens")
    func rebaseNamesDropped() {
        var edits = LensEdits(stored: [named("Writing")])
        edits.lenses[0].lens.name = "Notes"
        edits.lenses.append(DraftLens(lens: named("mail"), stored: nil))
        edits.reach = ["Notes": [], "mail": ["Work"]]
        let (next, moved, dropped) = edits.rebased(onto: [named("Mail")])
        #expect(next.current.map(\.name) == ["Mail"])
        #expect(moved == ["Notes": "Writing", "mail": "Mail"])
        #expect(dropped.isEmpty)
        #expect(next.reach == ["Mail": ["Work"]])
    }

    /// The store has a lens of the lost one's page name, or none.
    @Test(
        "a lost lens's chords never go to another lens",
        arguments: [["Mail"], ["Mail", "Notes"]]
    )
    func rebaseLostNameInUse(store: [String]) {
        let seed = [named("Writing"), named("Mail")]
        var edits = LensEdits(stored: seed)
        edits.lenses[0].lens.name = "Notes"
        edits.lenses[1].lens.name = "Writing"
        edits.reach = ["Notes": ["Work"], "Writing": ["Home"]]
        let (next, moved, dropped) = edits.rebased(onto: store.map(named))
        #expect(next.current.first?.name == "Writing")
        #expect(moved.isEmpty)
        #expect(dropped == ["Notes"])
        #expect(next.reach == ["Writing": ["Home"]])
    }

    /// The new Writing gives way to the stored one, whose rename the
    /// store took; its picks and chords go with it.
    @Test(
        "a lens given its name back takes nothing of the new one",
        arguments: [nil, ["Work"]] as [Set<String>?]
    )
    func rebaseDropsTheNewLens(picks: Set<String>?) {
        var edits = LensEdits(stored: [named("Writing")])
        edits.lenses[0].lens.name = "Notes"
        edits.lenses.append(DraftLens(lens: named("Writing"), stored: nil))
        edits.reach = ["Writing": ["Home"]]
        edits.reach["Notes"] = picks
        let (next, moved, dropped) = edits.rebased(
            onto: [named("Writing"), named("Notes")]
        )
        #expect(next.current.map(\.name) == ["Writing", "Notes"])
        #expect(next.reach["Writing"] == picks)
        #expect(moved == ["Notes": "Writing"])
        #expect(dropped == ["Writing"])
    }

    @Test("a draft that changes nothing is inert")
    func inertDraft() {
        let stored = [named("Writing")]
        var edits = LensEdits(stored: stored)
        #expect(edits.isInert(over: stored))
        edits.reach["Writing"] = []
        #expect(!edits.isInert(over: stored))
    }

    @Test("a swap re-keys both chords; a custom label stays")
    func catalogSwap() {
        let writing = KeybindingCatalog.toggleLens("Writing")
        let reading = KeybindingCatalog.toggleLens("Reading")
        let layer = KeyLayer(
            name: KeyLayer.defaultName,
            bindings: [
                KeyBinding(
                    combo: "w",
                    lua: writing.lua,
                    kind: .navigation,
                    label: writing.label
                ),
                KeyBinding(
                    combo: "r",
                    lua: reading.lua,
                    kind: .navigation,
                    label: "Mine"
                ),
            ]
        )
        let swapped = LensLuaArg.renamed(
            in: [layer],
            ["Writing": "Reading", "Reading": "Writing"]
        )
        let rows = swapped[0].bindings
        #expect(rows.map(\.lua) == [reading.lua, writing.lua])
        #expect(rows.map(\.label) == [reading.label, "Mine"])
    }
}
