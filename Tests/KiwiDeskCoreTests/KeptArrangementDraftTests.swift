import Testing

@testable import KiwiDeskCore

/// A kept arrangement value in a Settings draft that renamed or
/// deleted what it names (#4480).
@Suite("Kept arrangement in a draft (#4480)")
struct KeptArrangementDraftTests {
    private func leaves() throws -> KeptLeaves {
        let one = try #require(ScreenSlotKey(count: 1, number: 1))
        let lineup = try #require(
            Lineup(name: "Desk", count: 1, cells: [one: "1"])
        )
        return KeptLeaves(
            fallback: .init("1"),
            lineups: [.init("Desk", lineup)]
        )
    }

    @Test("the draft's names stand")
    func renamed() throws {
        var draft = GuiConfig()
        draft.spaces = ["mail"]
        draft.apply(
            LiveProfileEdit.kept(try leaves()).inNames(
                spaces: ["1": "mail"],
                lineups: ["Desk": "Post"]
            )
        )
        #expect(draft.fallbackSpace == "mail")
        #expect(draft.lineups.map(\.name) == ["Post"])
        #expect(draft.lineups.first?.cells.values.map(\.raw) == ["mail"])
    }

    @Test("a Space the draft deleted stays out")
    func deleted() throws {
        var draft = GuiConfig()
        draft.spaces = ["2"]
        draft.apply(.kept(try leaves()))
        #expect(draft.fallbackSpace == nil)
        #expect(draft.lineups.first?.cells.isEmpty == true)
    }

    @Test("a kept deletion takes the draft's lineup out")
    func deletion() throws {
        var draft = GuiConfig()
        draft.spaces = ["1"]
        draft.apply(.kept(try leaves()))
        try #require(draft.lineups.count == 1)
        draft.apply(.kept(KeptLeaves(lineups: [.init("Desk", nil)])))
        #expect(draft.lineups.isEmpty)
    }
}
