import CryptoKit
import Foundation

/// Which version of each synced file this Mac and its sync folder
/// last agreed on (#2324 slice 3), by content hash — never by
/// modification date, which a sync app rewrites. A side that still
/// holds the agreed version did not change; the other side's
/// change is then the one to copy across. Our own copies leave both
/// sides equal, so they are never echoed back.
///
/// An update rewrites this Mac's files with no change of the user's,
/// so a file it took from the agreed version is `carried` and counts
/// as unchanged here (#4611). The map is optional and adds no format:
/// a build before it reads the ledger and drops the map, and this
/// build reads a ledger without one.
///
/// Kept in `MachineLocation`'s folder: it names this Mac's copy,
/// and another Mac's ledger is not this one.
struct SyncLedger: Codable, Equatable, Sendable {
    static let fileName = "sync-state.json"
    static let currentFormat = 1

    var format = SyncLedger.currentFormat
    /// The folder the hashes were agreed with, as the user named
    /// it; a ledger for another folder answers nothing.
    var folder: String
    /// Path below the setup's root → SHA-256, hex.
    var agreed: [String: String] = [:]
    /// Path → the hash KiwiDesk's own rewrite left here, kept while
    /// this Mac holds it and the folder does not; nil where there is
    /// none.
    var carried: [String: String]?

    /// Whether the user left `path` alone on this Mac, which holds it
    /// at `hash`: the agreed version, or the one KiwiDesk's own
    /// rewrite left. A file missing here counts only where none was
    /// agreed.
    func isUnchangedHere(_ hash: String?, at path: String) -> Bool {
        hash == agreed[path] || (hash != nil && hash == carried?[path])
    }

    /// The ledger once a pass left the two sides at `here` and `there`.
    /// A path they hold alike is agreed; one a failed copy left apart
    /// keeps its earlier agreement, and its carried hash while this Mac
    /// still holds it.
    func agreeing(
        here: [String: String],
        there: [String: String]
    ) -> SyncLedger {
        var next = self
        for path in Set(here.keys).union(there.keys).union(agreed.keys)
        where here[path] == there[path] {
            next.agreed[path] = here[path]
        }
        let kept = (carried ?? [:]).filter { path, hash in
            here[path] == hash && there[path] != hash
        }
        next.carried = kept.isEmpty ? nil : kept
        return next
    }

    /// The ledger once KiwiDesk itself took this Mac's files from
    /// `before` to `after`. A file that was neither the agreed one
    /// nor one carried earlier holds the user's change and is never
    /// carried. One the rewrite made new counts like any other.
    func carrying(
        from before: [String: String],
        to after: [String: String]
    ) -> SyncLedger {
        var next = self
        var carried = carried ?? [:]
        for (path, hash) in after
        where hash != agreed[path] && isUnchangedHere(before[path], at: path) {
            carried[path] = hash
        }
        next.carried = carried.isEmpty ? nil : carried
        return next
    }

    /// The ledger stored at `url` for `folder`, nil where there is
    /// none, it names another folder or it does not read.
    static func load(from url: URL, for folder: URL) -> SyncLedger? {
        guard let data = try? Data(contentsOf: url),
            let ledger = try? JSONDecoder().decode(
                SyncLedger.self,
                from: data
            ),
            ledger.format <= currentFormat,
            ledger.folder == folder.standardizedFileURL.path
        else { return nil }
        return ledger
    }

    func save(to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: url, options: .atomic)
    }

    /// `data`'s SHA-256, hex.
    static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }
            .joined()
    }
}
