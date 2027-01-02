import Foundation
import Testing

@testable import KiwiDeskCore

/// What the ledger carries across KiwiDesk's own rewrite (#4611),
/// and that its file reads on both sides of the change.
@Suite("The sync ledger carries KiwiDesk's own rewrites (#4611)")
struct SyncLedgerCarryTests {
    private let ledger = SyncLedger(folder: "/f", agreed: ["a": "1"])

    @Test("A file that was the agreed one is carried")
    func agreedIsCarried() {
        let next = ledger.carrying(from: ["a": "1"], to: ["a": "2"])
        #expect(next.carried == ["a": "2"])
        #expect(next.agreed == ["a": "1"])
    }

    @Test("A carried file is carried on by the next rewrite")
    func carriedIsCarriedOn() {
        let next = ledger.carrying(from: ["a": "1"], to: ["a": "2"])
            .carrying(from: ["a": "2"], to: ["a": "3"])
        #expect(next.carried == ["a": "3"])
    }

    @Test("A file the user changed is not carried")
    func editIsNotCarried() {
        #expect(
            ledger.carrying(from: ["a": "mine"], to: ["a": "2"])
                == ledger
        )
        let carried = ledger.carrying(from: ["a": "1"], to: ["a": "2"])
        #expect(
            carried.carrying(from: ["a": "mine"], to: ["a": "3"]).carried
                == ["a": "2"]
        )
    }

    @Test("A file the user deleted is not carried when it is made anew")
    func deletionIsNotCarried() {
        #expect(ledger.carrying(from: [:], to: ["a": "2"]) == ledger)
    }

    @Test("A file the rewrite made is carried; an untouched one is not")
    func newAndUntouched() {
        #expect(
            ledger.carrying(from: ["a": "1"], to: ["a": "1", "b": "9"])
                .carried == ["b": "9"]
        )
        #expect(
            ledger.carrying(from: ["a": "1"], to: ["a": "1"]) == ledger
        )
    }

    /// 6.4.0's ledger, as its coder reads and writes it.
    private struct Shipped: Codable {
        var format = 1
        var folder: String
        var agreed: [String: String] = [:]
    }

    @Test("6.4.0 reads a ledger that carries, and we read 6.4.0's")
    func crossesVersions() throws {
        let root =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-ledger-\(UUID().uuidString)")
        let url = root.appendingPathComponent(SyncLedger.fileName)
        var ours = ledger
        ours.carried = ["a": "2"]
        try ours.save(to: url)
        let folder = URL(fileURLWithPath: "/f", isDirectory: true)
        #expect(SyncLedger.load(from: url, for: folder) == ours)
        let shipped = try JSONDecoder().decode(
            Shipped.self,
            from: Data(contentsOf: url)
        )
        // The newest format 6.4.0 loads.
        #expect(shipped.format == 1)
        #expect(shipped.agreed == ["a": "1"])
        try JSONEncoder().encode(shipped).write(to: url)
        #expect(SyncLedger.load(from: url, for: folder) == ledger)
    }
}
