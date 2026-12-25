import AppKit
import Testing

@testable import KiwiDeskCore

/// A copy made on another device (Universal Clipboard), as the
/// recorder treats it by its setting (#4167). The mark is the one
/// macOS 27.3's libraries name; no real copy was seen with it.
@Suite("Clipboard copies from another device (#4167)")
@MainActor
struct ClipboardRemoteCopyTests {
    private let bench = ClipboardBench()
    private let mark = NSPasteboard.PasteboardType(
        "com.apple.is-remote-clipboard"
    )

    private var off: ClipboardSettings {
        var out = bench.settings
        out.recordsRemoteCopies = false
        return out
    }

    private func copyRemotely(_ text: String) {
        bench.copy(text)
        bench.board.setData(Data([1]), forType: mark)
    }

    @Test("On, it is recorded, under no app")
    func recorded() async throws {
        await bench.recorder.start(bench.settings)
        bench.copy("kiwi")
        await bench.tick()
        #expect(try await bench.items().first?.sourceApp == bench.app)
        // The same text again, so the item's own app gives way too.
        copyRemotely("kiwi")
        bench.now += 60
        await bench.tick()
        let items = try await bench.items()
        #expect(items.map(\.date) == [bench.now])
        #expect(items.map(\.sourceApp) == [nil])
    }

    @Test("Off, it changes nothing, stays to paste, and is not read")
    func off() async throws {
        await bench.recorder.start(off)
        bench.copy("kiwi")
        await bench.tick()
        let before = try await bench.items()
        #expect(before.count == 1)
        bench.now += 60
        copyRemotely("kiwi")
        await bench.tick()
        copyRemotely("melon")
        await bench.tick()
        #expect(try await bench.items() == before)
        #expect(bench.board.string(forType: .string) == "melon")
        let owner = CountingOwner()
        bench.board.declareTypes([.string, mark], owner: owner)
        await bench.tick()
        #expect(owner.asked == 0)
        #expect(try await bench.items() == before)
    }

    @Test("Switched off before the read, its data is not asked for")
    func offWhileSettling() async throws {
        await bench.recorder.start(bench.settings)
        let owner = CountingOwner()
        bench.board.declareTypes([.string, mark], owner: owner)
        bench.whileSettling = { [bench, off = off] in
            await bench.recorder.apply(off)
        }
        await bench.tick()
        #expect(owner.asked == 0)
        #expect(try await bench.items().isEmpty)
    }

    @Test("Switched off during the read, the copy is dropped")
    func offWhileReading() async throws {
        await bench.recorder.start(bench.settings)
        let gate = DispatchSemaphore(value: 0)
        let owner = HungOwner(gate)
        bench.board.declareTypes([.string, mark], owner: owner)
        bench.fire()
        #expect(await pollUntil { owner.isAsked })
        bench.recorder.apply(off)
        gate.signal()
        await bench.settle()
        #expect(try await bench.items().isEmpty)
    }
}

private final class CountingOwner: NSObject {
    private(set) var asked = 0

    @objc func pasteboard(
        _ sender: NSPasteboard,
        provideDataForType type: NSPasteboard.PasteboardType
    ) {
        asked += 1
        sender.setString("far", forType: type)
    }
}
