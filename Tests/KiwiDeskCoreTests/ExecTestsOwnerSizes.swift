import Foundation
import Testing

/// `scripts/owner-sizes.sh` carries the owner's sizes over a whole run
/// of swaps, on `DeskSizesStub`'s made-up desk. The scripts that source
/// it are never run up to their stop, which would reach the real
/// KiwiDesk.
@Suite("the owner's sizes outlast a run of swaps")
struct ExecTestsOwnerSizes {
    private func swapOut(_ desk: DeskSizesStub, prev: String) throws {
        try Data("prev=\(prev)\nmine=/b/KiwiDesk.app\n".utf8)
            .write(to: desk.swap)
        let run = try desk.swapping(#"record_sizes "$APP" "$STATE""#)
        try #require(run.status == 0, "\(run.stdout)\(run.stderr)")
        try desk.relaunch()
    }

    private func isOwed(_ desk: DeskSizesStub) -> Bool {
        FileManager.default.fileExists(atPath: desk.file.path)
    }

    /// The second swap finds a desk whose sizes the first quit reset.
    @Test("two swaps record once and give back once")
    func severalSwaps() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        try swapOut(desk, prev: desk.app.path)
        let between = try desk.swapping(
            #"give_back_sizes "$APP" "$STATE" --more"#
        )
        #expect(between.status == 0, "\(between.stderr)")
        #expect(try desk.calls().isEmpty)
        try swapOut(desk, prev: desk.app.path)
        let last = try desk.swapping(#"give_back_sizes "$APP" "$STATE""#)
        #expect(last.status == 0, "\(last.stdout)\(last.stderr)")
        #expect(
            try desk.slots()
                == ["1/1": 748, "1/2": 600, "2/1": 500, "2/3": 1439]
        )
        let sent = try desk.calls().filter { $0.hasPrefix("resize") }
        #expect(sent.count == 3)
        #expect(!isOwed(desk))
    }

    @Test("a size owed for longer than a run gives way to a new one")
    func oldRecordGivesWay() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        _ = try desk.run("record")
        try desk.set(["slots": ["1/1": 900, "1/2": 600, "2/1": 500]])
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSinceNow: -13 * 3600)],
            ofItemAtPath: desk.file.path
        )
        _ = try desk.run("record")
        try desk.relaunch()
        #expect(try desk.run("restore").status == 0)
        #expect(try desk.slots()["1/1"] == 900)
    }

    /// Here the KiwiDesk running is a build another swap opened.
    @Test("a stand-in's sizes are neither recorded nor changed")
    func standInIsLeft() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        try swapOut(desk, prev: "/owner/KiwiDesk.app")
        try FileManager.default.removeItem(at: desk.file)
        let run = try desk.swapping(
            #"""
            record_sizes "$APP" "$STATE.second"
            [ -f "$SIZES" ] && echo recorded
            echo '[]' > "$SIZES"
            give_back_sizes "$APP" "$STATE.second"
            """#
        )
        #expect(run.status == 0, "\(run.stderr)")
        #expect(!run.stdout.contains("recorded"))
        #expect(try desk.calls().isEmpty)
        #expect(isOwed(desk))
    }

    /// Its script died, and the owner opened their KiwiDesk by hand.
    @Test("a swap that never ended holds nothing back")
    func deadSwapHoldsNothing() throws {
        let desk = try DeskSizesStub()
        defer { desk.remove() }
        try swapOut(desk, prev: desk.app.path)
        let run = try desk.swapping(#"give_back_sizes "$APP" """#)
        #expect(run.status == 0, "\(run.stdout)")
        #expect(try desk.slots()["1/1"] == 748)
        #expect(!isOwed(desk))
    }
}
