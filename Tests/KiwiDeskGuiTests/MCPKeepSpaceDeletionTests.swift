import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Deleting a Space takes its cell out of an unkept lineup, which
/// stays this session's to keep (#4480); a load still replaces it.
@Suite("MCP keep across a Space's deletion (#4480)")
struct MCPKeepSpaceDeletionTests {
    private static let id = "/arrangement/lineups/Desk"

    private func leaf(_ value: String) -> TouchedLeaf {
        TouchedLeaf(
            id: Self.id,
            owner: .profile,
            notKeepable: nil,
            value: .string(value)
        )
    }

    /// The ledger after a define and a `replacing` change of its value.
    private func ledger(deletesSpace: Bool) -> MCPKeepLedger {
        let ledger = MCPKeepLedger()
        ledger.absorb(
            ChangeReport(profile: "Work", touched: [leaf("a")], watched: [])
        )
        ledger.absorb(
            ChangeReport(
                profile: "Work",
                touched: [leaf("b")],
                watched: [leaf("b")]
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
