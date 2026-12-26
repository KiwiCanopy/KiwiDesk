import Foundation
import Testing

@testable import KiwiDeskCore

/// What the GUI is told of the history (#4167): one that cannot be
/// read is never an empty one.
@Suite("Clipboard facade (#4167)")
@MainActor
struct ClipboardFacadeTests {
    private func settings() -> ClipboardSettings {
        var out = ClipboardSettings()
        out.isEnabled = true
        return out
    }

    @Test("Off is not stopped, and neither reads as empty")
    func off() async {
        let core = makeTestCore()
        #expect(!core.isClipboardOn)
        #expect(core.clipboardRecording == .off)
        #expect(await core.clipboardReading() == .unavailable(.notOpen))
        #expect(await core.searchClipboard("kiwi", appNames: [:]) == nil)
        #expect(await core.pickClipboardItem(UUID(), plain: false) == .notOpen)
        await core.clipboard.start(settings())
        core.clipboard.stop()
        #expect(core.isClipboardOn)
        #expect(core.clipboardRecording == .stopped)
    }

    @Test("Each history that did not open says why")
    func unavailable() async {
        let core = makeTestCore()
        // The test core has no hardware id.
        await core.clipboard.start(settings())
        #expect(core.clipboardRecording == .unavailable)
        #expect(await core.clipboardReading() == .unavailable(.files))
        let desk = ClipboardDesk()
        desk.keys.failReads(errSecInteractionNotAllowed)
        core.clipboard.store = desk.store()
        await core.clipboard.start(settings())
        #expect(await core.clipboardReading() == .unavailable(.key))
        desk.keys.failReads(nil)
        await core.clipboard.start(settings())
        core.clipboard.machine.deniesReads = { _ in true }
        await core.clipboard.start(settings())
        #expect(core.clipboardRecording == .readsDenied)
        #expect(await core.clipboardReading() == .items([]))
    }

    @Test("An open history reads, and says when favorites fill it")
    func open() async {
        let core = makeTestCore()
        let desk = ClipboardDesk()
        core.clipboard.store = desk.store()
        core.clipboard.machine.frontPID = { 501 }
        var signals = 0
        core.onClipboardChange = { signals += 1 }
        await core.clipboard.start(settings())
        #expect(signals > 0)
        #expect(await core.clipboardReading() == .items([]))
        #expect(core.clipboardRecording == .recording)
        core.clipboard.refusal = .favoritesFillLimit
        #expect(core.clipboardRecording == .favoritesFillLimit)
        #expect(core.enterClipboard() == ClipboardPasteTarget(pid: 501))
        #expect(await core.searchClipboard("kiwi", appNames: [:]) == [])
        core.leaveClipboard()
        #expect(await core.searchClipboard("kiwi", appNames: [:]) == nil)
    }

    @Test("A long search hands over its first rows")
    func parts() async {
        let core = makeTestCore()
        core.clipboard.store = ClipboardDesk().store()
        core.clipboard.search = ClipboardSearch(partsAfter: .zero)
        await core.clipboard.start(settings())
        _ = await core.clipboard.store.record(
            clipboardText("kiwi"),
            settings: settings()
        )
        _ = core.enterClipboard()
        await confirmation { told in
            _ = await core.searchClipboard("kiwi", appNames: [:]) {
                if $0.count == 1 { told() }
            }
        }
    }
}
