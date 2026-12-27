import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The settings file changed under the page (#4167).
extension ClipboardHistoryPageTests {
    /// An edit made outside may hold a shorter time: a change goes
    /// over the settings this run knows.
    @Test(
        "a file changed by hand brings nothing along",
        arguments: [
            ClipboardSettingChange.skipLargerThan(10), .historyLimit(250),
        ]
    )
    func fileMoved(change: ClipboardSettingChange) async throws {
        let model = try await recording([1, 48])
        var edited = try #require(file(model))
        var expected = edited
        expected.apply(change)
        edited.removeAfter = .day
        try model.core.clipboard.file.write(edited)
        await model.pickClipboard(change)?.value
        #expect(model.clipboard.question == nil)
        #expect(file(model) == expected)
        #expect(model.core.clipboardSettings == expected)
    }

    /// Repaired between the look and the press.
    @Test("saving again over a file that reads changes nothing")
    func readsAgain() async throws {
        let model = try await recording([1])
        model.saveClipboardSettingsAgain()
        #expect(model.clipboard.failure == nil)
        #expect(model.core.clipboardRecording == .recording)
        let whole = try Data(contentsOf: model.core.clipboard.file.url)
        try Data("{".utf8).write(to: model.core.clipboard.file.url)
        await model.core.clipboard.resume()
        #expect(model.core.clipboardRecording == .unavailable)
        try whole.write(to: model.core.clipboard.file.url)
        model.saveClipboardSettingsAgain()
        await model.refreshClipboard().value
        let line = ClipboardHistoryStatus.line(
            isOn: true,
            recording: model.core.clipboardRecording,
            state: model.clipboard
        )
        #expect(line?.acts == [.retry])
        // Only Try Again takes up what the file says now.
        #expect(model.core.clipboardRecording == .unavailable)
        #expect(try Data(contentsOf: model.core.clipboard.file.url) == whole)
        model.retryClipboard()
        #expect(
            await pollUntil { model.core.clipboardRecording == .recording }
        )
    }

    /// This run knows only the defaults, and a change built on them
    /// would write them over what the user repaired.
    @Test("a file repaired but not taken up yet is not changed")
    func repairedUnread() async throws {
        let model = try await recording([48])
        let recorder = model.core.clipboard
        var repaired = try #require(file(model))
        repaired.removeAfter = .month
        recorder.shutDown()
        try Data("{".utf8).write(to: recorder.file.url)
        recorder.knowsStored = false
        recorder.stored = ClipboardSettings()
        recorder.adoptStored()
        #expect(recorder.isOn)
        #expect(!recorder.knowsStored)
        try recorder.file.write(repaired)
        await model.pickClipboard(.skipLargerThan(10))?.value
        #expect(model.clipboard.failure != nil)
        #expect(file(model) == repaired)
    }
}
