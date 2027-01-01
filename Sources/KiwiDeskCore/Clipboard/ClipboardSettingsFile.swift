import Foundation

/// `clipboard/settings.json` (#4167): on this Mac only, apart from
/// the history beside it, and holding no content. A reader learns
/// which of four things the file is, since only a file that reads
/// may start a recording or finish a delete.
struct ClipboardSettingsFile: Sendable {
    static let fileName = "settings.json"
    /// A change to the stored shape bumps it and owes a crossing.
    static let format = 1

    enum Stored: Equatable {
        case absent
        case loaded(ClipboardSettings)
        /// There, and not readable as settings.
        case corrupt
        case newer(Int)
    }

    let vault: ClipboardVault
    /// Where a corrupt file's copy goes before a write (#2324).
    let backups: URL?

    var url: URL { vault.directory.appendingPathComponent(Self.fileName) }

    /// `read`, by what is at stake. A history without its file counts
    /// as unreadable: nobody turned it off, and opening it under the
    /// default limits may delete from it. A file that does not read
    /// counts as absent where no history is there to lose.
    func readBesideHistory() -> Stored {
        switch read() {
        case .absent, .corrupt: vault.hasHistory ? .corrupt : .absent
        case let found: found
        }
    }

    func read() -> Stored {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return .absent
        } catch {
            return .corrupt
        }
        if let newer = NewerFormatOnDisk.newerFormat(
            of: data,
            knows: Self.format
        ) {
            return .newer(newer)
        }
        return Self.decode(data).map(Stored.loaded) ?? .corrupt
    }

    /// Refuses a newer build's file, and keeps a corrupt one's copy.
    func write(_ settings: ClipboardSettings) throws {
        if let newer = newerFormat() { throw newer }
        CorruptFile.keepBeforeOverwrite(url, in: backups) {
            Self.decode($0) != nil
        }
        try vault.prepareDirectory()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try vault.beforeWrite()
        try encoder.encode(Body(settings)).write(to: url, options: .atomic)
    }

    /// Only for "off" on a full disk (`ClipboardRecorder.turnOff`).
    func remove() throws {
        do {
            try FileManager.default.removeItem(at: url)
        } catch CocoaError.fileNoSuchFile {}
    }

    func newerFormat() -> NewerFormatOnDisk? {
        NewerFormatOnDisk.check(url, .clipboard, knows: Self.format)
    }

    private static func decode(_ data: Data) -> ClipboardSettings? {
        guard let body = try? JSONDecoder().decode(Body.self, from: data),
            body.format == format
        else { return nil }
        return body.settings
    }

    /// The stored shape: every key, every time.
    private struct Body: Codable {
        let format: Int
        let enabled: Bool
        let removeAfter: ClipboardSettings.RemoveAfter
        let historyLimit: Int
        let skipLargerThan: Int
        let mergeWithin: TimeInterval
        let skipApps: [String]
        let recordRemoteCopies: Bool

        enum CodingKeys: String, CodingKey {
            case format
            case enabled
            case removeAfter = "remove_after"
            case historyLimit = "history_limit"
            case skipLargerThan = "skip_larger_than"
            case mergeWithin = "merge_within"
            case skipApps = "skip_apps"
            case recordRemoteCopies = "record_remote_copies"
        }

        init(_ settings: ClipboardSettings) {
            format = ClipboardSettingsFile.format
            enabled = settings.isEnabled
            removeAfter = settings.removeAfter
            historyLimit = settings.historyLimit
            skipLargerThan = settings.skipLargerThan
            mergeWithin = settings.mergeWithin
            skipApps = settings.skipApps
            recordRemoteCopies = settings.recordsRemoteCopies
        }

        var settings: ClipboardSettings {
            var out = ClipboardSettings()
            out.isEnabled = enabled
            out.removeAfter = removeAfter
            out.historyLimit = historyLimit
            out.skipLargerThan = skipLargerThan
            out.mergeWithin = mergeWithin
            out.skipApps = skipApps
            out.recordsRemoteCopies = recordRemoteCopies
            return out
        }
    }
}
