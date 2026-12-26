import Foundation
import Testing

@testable import KiwiDeskCore

/// `clipboard/settings.json`: its shape, and the four things a read
/// can find (#4167).
@Suite("Clipboard settings file (#4167)")
struct ClipboardSettingsFileTests {
    private let desk = ClipboardDesk()
    private var backups: URL {
        desk.machine.appendingPathComponent("backups")
    }
    private var file: ClipboardSettingsFile {
        ClipboardSettingsFile(vault: desk.vault, backups: backups)
    }

    /// No value at its default, so a key lost either way shows.
    private var changed: ClipboardSettings {
        var out = ClipboardSettings()
        out.isEnabled = true
        out.removeAfter = .year
        out.historyLimit = 250
        out.skipLargerThan = 0
        out.mergeWithin = 5
        out.skipApps = ["com.example.secret"]
        out.recordsRemoteCopies = false
        return out
    }

    private func put(_ text: String) throws {
        try desk.vault.prepareDirectory()
        try Data(text.utf8).write(to: file.url)
    }

    @Test("Off, a week, 1 GB and 50 MB are the defaults")
    func defaults() {
        let settings = ClipboardSettings()
        #expect(!settings.isEnabled)
        #expect(settings.removeAfter == .week)
        #expect(settings.historyLimitBytes == 1_000_000_000)
        #expect(settings.skipLargerThanBytes == 50_000_000)
        #expect(settings.mergeWithin == 30)
        #expect(settings.skipApps.isEmpty)
        #expect(settings.recordsRemoteCopies)
    }

    @Test("Every setting comes back, and no history folder with it")
    func roundTrip() throws {
        #expect(file.read() == .absent)
        #expect(desk.files().isEmpty)
        try file.write(changed)
        #expect(file.read() == .loaded(changed))
        #expect(!desk.vault.hasHistory)
        let unlike = zip(
            Mirror(reflecting: changed).children,
            Mirror(reflecting: ClipboardSettings()).children
        ).filter { "\($0.value)" == "\($1.value)" }
        #expect(unlike.isEmpty, "a setting this fixture leaves alone")
    }

    /// The literal is format 1 on disk: never edit it to clear a red.
    @Test("Format 1 reads as written")
    func formatOne() throws {
        try put(
            """
            {"format": 1, "enabled": true, "remove_after": "year",
             "history_limit": 250, "skip_larger_than": 0,
             "merge_within": 5, "skip_apps": ["com.example.secret"],
             "record_remote_copies": false}
            """
        )
        #expect(file.read() == .loaded(changed))
    }

    /// A renamed step would make every file that holds it corrupt.
    @Test("The steps of Remove items after keep their stored names")
    func storedSteps() {
        #expect(
            ClipboardSettings.RemoveAfter.allCases.map(\.rawValue)
                == ["hour", "day", "week", "month", "year"]
        )
    }

    @Test("A damaged file is corrupt, never off, and keeps a copy")
    func corrupt() throws {
        for text in ["", "{", #"{"format": 1, "enabled": false}"#] {
            try put(text)
            #expect(file.read() == .corrupt)
        }
        try file.write(changed)
        #expect(file.read() == .loaded(changed))
        #expect(desk.files().keys.contains { $0.hasSuffix(".corrupt") })
    }

    @Test("A newer build's file is not written over")
    func newer() throws {
        try put(#"{"format": 2, "enabled": false}"#)
        let before = desk.files()
        #expect(file.read() == .newer(2))
        #expect(throws: NewerFormatOnDisk(artifact: .clipboard, format: 2)) {
            try file.write(changed)
        }
        #expect(desk.files() == before)
    }

    @Test("A newer settings file raises the clipboard's issue")
    @MainActor
    func latch() throws {
        let core = makeTestCore()
        let vault = core.clipboardVault
        try vault.prepareDirectory()
        try Data(#"{"format": 2}"#.utf8).write(
            to: core.clipboardSettingsFile.url
        )
        #expect(
            core.storeNewerFormats()
                == [NewerFormatOnDisk(artifact: .clipboard, format: 2)]
        )
    }
}
