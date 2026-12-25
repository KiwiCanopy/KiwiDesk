import Testing

@testable import KiwiDesk

/// What a drawer on the Shortcuts page returns to once a filter
/// clears (#4152), and what a landing leaves open.
@Suite("Shortcuts drawer memory (#4152)")
@MainActor
struct ShortcutsDrawerMemoryTests {
    private let memory = ShortcutsDrawerMemory()

    private func arrive(
        _ open: Bool,
        atRest: Bool = false,
        text: String = ""
    ) -> Bool {
        memory.arrive("d", isOpen: open, atRest: atRest, text: text)
    }

    private func typed(
        _ open: Bool,
        from before: String,
        to now: String
    ) -> Bool {
        memory.typed("d", isOpen: open, from: before, to: now)
    }

    @Test("with no filter a drawer arrives open where at rest it is")
    func arrival() {
        #expect(arrive(false, atRest: true))
        #expect(!arrive(false))
        #expect(arrive(true))
    }

    @Test("a filter opens a drawer, and clearing it folds it back")
    func filterOpens() {
        #expect(typed(false, from: "", to: "t"))
        memory.toggled("d", isOpen: true, text: "t")
        #expect(typed(true, from: "t", to: "tr"))
        #expect(!typed(true, from: "tr", to: ""))
    }

    /// The first letter may take the card away before the drawer hears
    /// of it, and its view comes back new.
    @Test("a drawer whose view left comes back as the user had it")
    func viewLeaves() {
        #expect(arrive(false, atRest: true))
        memory.toggled("d", isOpen: false, text: "")
        #expect(!arrive(false, atRest: true))
        // First seen under a filter: its arrival state is kept.
        #expect(
            memory.arrive("e", isOpen: false, atRest: true, text: "t")
        )
        #expect(memory.typed("e", isOpen: false, from: "t", to: ""))
    }

    @Test("closed under a filter it stays closed until the text changes")
    func closedUnderFilter() {
        #expect(arrive(false, text: "t"))
        memory.toggled("d", isOpen: false, text: "t")
        #expect(!arrive(false, text: "t"))
        #expect(arrive(false, text: "tr"))
    }

    @Test("a landing leaves the drawers the filter opened open")
    func landing() {
        let model = makeTestModel()
        let drawers = model.shortcutsPage.drawers
        model.nav.shortcutsFilter = "t"
        #expect(drawers.typed("d", isOpen: false, from: "", to: "t"))
        model.clearShortcutsFilter()
        #expect(drawers.typed("d", isOpen: true, from: "t", to: ""))
    }

    /// A drawer closed by hand must not fold over the row a search or
    /// a Go to lands on.
    @Test("a landing with no filter forgets a closed drawer")
    func landingWithoutFilter() {
        let model = makeTestModel()
        let drawers = model.shortcutsPage.drawers
        func arrive() -> Bool {
            drawers.arrive("d", isOpen: false, atRest: true, text: "")
        }
        drawers.toggled("d", isOpen: false, text: "")
        #expect(!arrive())
        model.clearShortcutsFilter()
        #expect(arrive())
    }

    /// Clearing a filter folds the drawer in code, which its view
    /// reports back like a click.
    @Test("a filter pins no drawer the user never touched")
    func filterIsNoToggle() {
        #expect(!arrive(false))
        #expect(typed(false, from: "", to: "t"))
        memory.toggled("d", isOpen: true, text: "t")
        #expect(!typed(true, from: "t", to: ""))
        memory.toggled("d", isOpen: false, text: "")
        // What opens it at rest came true since.
        #expect(arrive(false, atRest: true))
    }

    @Test("the same text entered again opens it again")
    func sameTextAgain() {
        #expect(arrive(false, text: "t"))
        memory.toggled("d", isOpen: false, text: "t")
        #expect(!typed(false, from: "t", to: ""))
        #expect(arrive(false, text: "t"))
    }
}
