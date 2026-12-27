import Foundation
import Testing

@testable import KiwiDeskCore

/// A clear against a copy no tick has recorded yet (#4354).
@Suite("Clipboard clear and a waiting copy (#4354)")
@MainActor
struct ClipboardClearWaitingTests {
    private let bench = ClipboardBench()
    private let all = ClipboardClearScope(
        dates: .distantPast ... .distantFuture
    )

    private func previews() async throws -> [String?] {
        try await bench.items().map(\.preview)
    }

    @Test("A copy made just before the clear goes with it")
    func waitingCopy() async throws {
        await bench.recorder.start(bench.settings)
        bench.copy("before")
        #expect(await bench.recorder.clear(all, includingFavorites: false))
        await bench.tick()
        #expect(try await previews().isEmpty)
    }

    @Test("A copy made just after the clear is kept")
    func nextCopy() async throws {
        await bench.recorder.start(bench.settings)
        bench.copy("before")
        #expect(await bench.recorder.clear(all, includingFavorites: false))
        bench.copy("after")
        await bench.tick()
        #expect(try await previews() == ["after"])
    }

    @Test("A copy being read goes with the clear")
    func copyBeingRead() async throws {
        await bench.recorder.start(bench.settings)
        let (recorder, all) = (bench.recorder, all)
        bench.whileSettling = {
            _ = await recorder.clear(all, includingFavorites: false)
        }
        bench.copy("before")
        bench.fire()
        let read = try #require(recorder.captureInFlight)
        await read.value
        // Or `settle` would wait on it for ever.
        try #require(recorder.captureInFlight == nil)
        await bench.tick()
        #expect(try await previews().isEmpty)
        // The read given up holds up no later one.
        bench.whileSettling = nil
        bench.copy("after")
        await bench.tick()
        #expect(try await previews() == ["after"])
    }

    @Test("A clear while reads are refused records nothing made then")
    func refusedReads() async throws {
        await bench.recorder.start(bench.settings)
        bench.isDenied = true
        await bench.tick()
        #expect(await bench.recorder.clear(all, includingFavorites: false))
        bench.copy("meanwhile")
        bench.isDenied = false
        await bench.tick()
        #expect(try await previews().isEmpty)
    }

    @Test("Clearing past days keeps the copy that waits")
    func pastRange() async throws {
        await bench.recorder.start(bench.settings)
        bench.copy("waiting")
        let past = ClipboardClearScope(
            dates: clipboardNoon.addingTimeInterval(
                -7_200
            )...clipboardNoon.addingTimeInterval(-3_600)
        )
        #expect(await bench.recorder.clear(past, includingFavorites: false))
        await bench.tick()
        #expect(try await previews() == ["waiting"])
    }
}
