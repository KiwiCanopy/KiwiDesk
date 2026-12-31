import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Deleting a Space takes its cell out of an unkept lineup, which
/// stays this session's to keep (#4480); a load still replaces it.
@Suite("MCP keep across a Space's deletion (#4480)")
struct MCPKeepSpaceDeletionTests {
    private static let id = "/arrangement/lineups/Desk"

    private func leaf(_ value: String?) -> TouchedLeaf {
        leaf(json: value.map(JSONValue.string))
    }

    private func leaf(
        json value: JSONValue?,
        stored: Bool = false
    ) -> TouchedLeaf {
        TouchedLeaf(
            id: Self.id,
            owner: .profile,
            notKeepable: nil,
            stored: stored,
            value: value
        )
    }

    private func lineup(_ cells: [String: JSONValue]) -> TouchedLeaf {
        leaf(
            json: .object(["name": .string("Desk"), "spaces": .object(cells)])
        )
    }

    /// The ledger after a define and a `replacing` change of its value.
    private func ledger(
        deletesSpace: Bool,
        left: TouchedLeaf? = nil
    ) -> MCPKeepLedger {
        let left = left ?? leaf("b")
        let ledger = MCPKeepLedger()
        ledger.absorb(
            ChangeReport(profile: "Work", touched: [leaf("a")], watched: [])
        )
        ledger.absorb(
            ChangeReport(
                profile: "Work",
                touched: [left],
                watched: [left]
            ),
            replacing: true,
            deletesSpace: deletesSpace
        )
        return ledger
    }

    @Test("the lineup stays pending, with nothing told as replaced")
    func staysPending() throws {
        let ledger = ledger(deletesSpace: true)
        #expect(ledger.pending.map(\.id) == [Self.id])
        let status = try #require(ledger.status())
        #expect(status.structure.objectValue?["replaced"] == nil)
    }

    /// Pending, a removal or an empty lineup would erase what the
    /// profile stores.
    @Test("a value the deletion emptied is replaced, not kept")
    func emptiedIsReplaced() throws {
        for left in [leaf(nil), lineup([:])] {
            let ledger = ledger(deletesSpace: true, left: left)
            #expect(ledger.pending.isEmpty)
            let status = try #require(ledger.status())
            #expect(status.structure.objectValue?["replaced"] != nil)
        }
    }

    @Test("a lineup with a cell left stays pending")
    func partOfALineupStays() {
        let left = lineup(["1/1": .string("1")])
        let ledger = ledger(deletesSpace: true, left: left)
        #expect(ledger.pending.map(\.id) == [Self.id])
    }

    @Test("a value gone from live and file alike is settled in silence")
    func goneFromBothIsSettled() {
        let left = leaf(json: nil, stored: true)
        let ledger = ledger(deletesSpace: true, left: left)
        #expect(ledger.pending.isEmpty)
        #expect(
            ledger.status()?.structure.objectValue?["replaced"] == nil
        )
    }

    @Test("another destructive command replaces it")
    func loadReplaces() throws {
        let ledger = ledger(deletesSpace: false)
        #expect(ledger.pending.isEmpty)
        let status = try #require(ledger.status())
        #expect(status.structure.objectValue?["replaced"] != nil)
    }

    @Test("the run tool names the deletion")
    func toolNamesTheDeletion() throws {
        let app = MCPKeepTests.FakeApp()
        app.touched["define_lineup"] = [leaf("a")]
        app.touched["delete_space"] = [leaf("b")]
        _ = try MCPKeepTests.run(app, "define_lineup")
        let result = try MCPKeepTests.call(
            app,
            MCPTools.runDestructive,
            ["command": .string("delete_space")]
        )
        #expect(MCPKeepTests.status(result)?["pending"] == .number(1))
        #expect(MCPKeepTests.status(result)?["replaced"] == nil)
    }
}
