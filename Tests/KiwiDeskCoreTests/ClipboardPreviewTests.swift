import Foundation
import Testing

@testable import KiwiDeskCore

/// The count Settings names before a shorter time or a smaller limit
/// deletes (#4167): the very items the next cleanup takes.
@Suite("Clipboard preview (#4167)")
@MainActor
struct ClipboardPreviewTests {
    private let bench = ClipboardBench()
    private var recorder: ClipboardRecorder { bench.recorder }

    /// Four copies a day apart, the oldest a favorite, each of
    /// `size` bytes.
    private func fill(_ size: Int) async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await pollUntil { recorder.status == .recording })
        await bench.tick()
        for text in ["a", "b", "c", "d"] {
            bench.copy(String(repeating: text, count: size))
            await bench.tick()
            await recorder.lastSweep?.value
            bench.now += 86_400
        }
        let items = try await bench.items()
        #expect(items.count == 4)
        #expect(await recorder.setFavorite(items[3].id, true))
    }

    @Test(
        "It names what the next cleanup deletes",
        arguments: [
            (ClipboardSettingChange.removeAfter(.day), 2),
            (.historyLimit(1), 3), (.historyLimit(2), 1),
            (.removeAfter(.year), 0), (.historyLimit(0), 0),
            (.skipLargerThan(1), 0),
        ]
    )
    func preview(_ change: ClipboardSettingChange, _ lost: Int) async throws {
        try await fill(600_000)
        let before = try await bench.items()
        let tally = try #require(await recorder.preview(change))
        #expect(tally.count == lost)
        #expect(try await bench.items() == before)
        try recorder.change(change)
        await bench.tick()
        await recorder.lastSweep?.value
        let after = try await bench.items()
        #expect(before.count - after.count == lost)
        #expect(after.contains { $0.isFavorite })
        let bytes = { (items: [ClipboardItem]) in
            items.reduce(0) { $0 + $1.blobBytes }
        }
        #expect(bytes(before) - bytes(after) == tally.bytes)
    }

    @Test("An item already due is no loss of the change")
    func alreadyDue() async throws {
        try await fill(10)
        // Past the week the settings keep, with no cleanup yet.
        bench.now += 30 * 86_400
        #expect(await recorder.preview(.removeAfter(.day))?.count == 0)
        #expect(await recorder.preview(.removeAfter(.month))?.count == 0)
    }

    @Test("A session's value counts as the one in force")
    func session() async throws {
        try await fill(600_000)
        recorder.beginConfigLoad()
        recorder.override(.historyLimit(2))
        recorder.finishConfigLoad()
        // Stored as 1 GB, yet a pick of 2 changes nothing in force.
        #expect(await recorder.preview(.historyLimit(2))?.count == 0)
        #expect(await recorder.preview(.historyLimit(1))?.count == 2)
    }

    @Test("A history that cannot be read has no count")
    func closed() async {
        #expect(await recorder.preview(.removeAfter(.hour)) == nil)
    }
}
