import Foundation

/// The history's files (#4167), under `clipboard/` in
/// `MachineLocation`'s folder: `history/index` and one write-once
/// file per blob in `history/blobs/`. It moves sealed bytes only,
/// and creates nothing until `prepare()`.
struct ClipboardVault: Sendable {
    static let folderName = "clipboard"
    static let indexName = "index"

    /// `clipboard/`, the `ConfigArtifact`.
    let directory: URL

    /// Asked before each file is written; a test throws here what a
    /// full disk answers.
    var beforeWrite: @Sendable () throws -> Void = {}
    /// Leaves a folder out of Time Machine.
    var exclude: @Sendable (URL) throws -> Void = Self.excludeFromBackup

    init(machineDirectory: URL) {
        directory = machineDirectory.appendingPathComponent(
            Self.folderName,
            isDirectory: true
        )
    }

    var history: URL {
        directory.appendingPathComponent("history", isDirectory: true)
    }
    private var blobs: URL {
        history.appendingPathComponent("blobs", isDirectory: true)
    }
    private var index: URL {
        history.appendingPathComponent(Self.indexName)
    }

    /// Creates the history's folders inside `clipboard/`.
    func prepare() throws {
        try prepareDirectory()
        for folder in [history, blobs] { try create(folder) }
    }

    private func create(_ folder: URL) throws {
        try FileManager.default.createDirectory(
            at: folder,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
    }

    /// Creates `clipboard/` alone, readable by this user alone, and
    /// leaves it out of Time Machine. `hasHistory` stays as it was.
    func prepareDirectory() throws {
        try create(directory)
        do {
            try exclude(directory)
        } catch {
            // On a full disk macOS says only that this failed (Cocoa 512
            // over OSStatus -20), so a write tells (#4355).
            try tryWriting()
            throw error
        }
    }

    private static func excludeFromBackup(_ folder: URL) throws {
        var excluded = URLResourceValues()
        excluded.isExcludedFromBackup = true
        var folder = folder
        try folder.setResourceValues(excluded)
    }

    private func tryWriting() throws {
        let probe = directory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: probe) }
        try beforeWrite()
        try Data(count: 4_096).write(to: probe)
    }

    /// The sealed index, nil where there is none. A file that is
    /// there and cannot be read throws: it is not a lost one.
    func readIndex() throws -> Data? { try read(index) }

    func readBlob(_ name: String) throws -> Data? {
        try read(blobs.appendingPathComponent(name))
    }

    func writeIndex(_ sealed: Data) throws { try write(sealed, to: index) }

    func writeBlob(_ sealed: Data, name: String) throws {
        try write(sealed, to: blobs.appendingPathComponent(name))
    }

    func blobNames() throws -> Set<String> {
        guard exists(blobs) else { return [] }
        return Set(
            try FileManager.default.contentsOfDirectory(atPath: blobs.path)
        )
    }

    /// Whether there is a history folder. Beside a switched-off
    /// history it says a delete was cut short.
    var hasHistory: Bool { exists(history) }

    /// Deletes the blobs `names` and answers those that stay; the
    /// next open sweeps them.
    func deleteBlobs(_ names: Set<String>) -> Set<String> {
        let left = names.filter {
            let url = blobs.appendingPathComponent($0)
            try? FileManager.default.removeItem(at: url)
            return exists(url)
        }
        stampFolders()
        return left
    }

    /// Deletes the list alone; the history then opens as empty.
    func deleteIndex() throws {
        guard exists(index) else { return }
        try FileManager.default.removeItem(at: index)
        stampFolders()
    }

    /// Deletes the index and every blob for good, never through the
    /// Trash, and keeps the folder `hasHistory` reads.
    func deleteContents() throws {
        for url in [index, blobs] where exists(url) {
            try FileManager.default.removeItem(at: url)
        }
    }

    func deleteFolder() throws {
        guard hasHistory else { return }
        try FileManager.default.removeItem(at: history)
    }

    /// The refusal owed to an index a newer build wrote (#2325),
    /// from its header alone: Config Issues asks on the main actor.
    func newerFormat() -> NewerFormatOnDisk? {
        guard let file = try? FileHandle(forReadingFrom: index)
        else { return nil }
        defer { try? file.close() }
        guard
            let head = try? file.read(upToCount: ClipboardSeal.formatBytes),
            let format = ClipboardSeal.format(of: head),
            format > ClipboardSeal.format
        else { return nil }
        return NewerFormatOnDisk(artifact: .clipboard, format: format)
    }

    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    private func read(_ url: URL) throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    /// Dates live only inside the index (#4167), so every file and
    /// folder here carries one constant date; a `ctime` cannot be
    /// set, and still tells when each was written. The file moves
    /// into place finished, so a failure leaves the old one; a
    /// temporary one left in `blobs/` is swept by the next open.
    private func write(_ sealed: Data, to url: URL) throws {
        let temporary = blobs.appendingPathComponent(UUID().uuidString)
        do {
            try beforeWrite()
            try sealed.write(to: temporary)
            try FileManager.default.setAttributes(
                [
                    .posixPermissions: 0o600,
                    .creationDate: Self.fileDate,
                    .modificationDate: Self.fileDate,
                ],
                ofItemAtPath: temporary.path
            )
            guard rename(temporary.path, url.path) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
        stampFolders()
    }

    /// A folder's own date moves with every file in it.
    private func stampFolders() {
        for folder in [blobs, history] {
            try? FileManager.default.setAttributes(
                [.modificationDate: Self.fileDate],
                ofItemAtPath: folder.path
            )
        }
    }

    static let fileDate = Date(timeIntervalSince1970: 946_684_800)
}
