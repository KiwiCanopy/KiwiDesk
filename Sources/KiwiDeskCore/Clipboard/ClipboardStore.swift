import CryptoKit
import Dispatch
import Foundation

/// The clipboard history of this Mac (#4167): the list in memory,
/// its sealed files and its key. It runs on a queue of its own, so
/// files, sealing and the keychain hold neither the main actor nor
/// the task pool (core-boundaries.md); no method suspends, so each
/// runs whole.
///
/// Closed until `open()`, and closed it creates, reads and records
/// nothing. It logs nothing itself: its answers are structure, and
/// carry no content and no dates.
actor ClipboardStore {
    private let queue = DispatchSerialQueue(
        label: "com.kiwicanopy.kiwidesk.clipboard"
    )
    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    let vault: ClipboardVault
    private let keys: any ClipboardKeyStoring
    private let device: @Sendable () -> String?

    /// nil while closed or unavailable.
    var opened: (seal: ClipboardSeal, index: ClipboardIndex)?
    /// Items deleted and still to be had back, newest last. Their
    /// files stay until `forgetDeleted`; a crash leaves them to the
    /// next open, which sweeps every file the list does not name.
    var deleted: [ClipboardItem] = []
    /// Files that stayed when they were to go; the next delete tries
    /// again, and so does an open.
    var leftovers: Set<String> = []
    /// Whether the stored list still names what was deleted (#4355).
    var owesIndex = false

    init(
        vault: ClipboardVault,
        keys: any ClipboardKeyStoring,
        device: @escaping @Sendable () -> String?
    ) {
        self.vault = vault
        self.keys = keys
        self.device = device
    }

    /// Why nothing can be recorded; every file is kept.
    enum Unavailable: Error, Equatable {
        case newerFormat(Int)
        case key(OSStatus)
        /// The hardware id did not read.
        case device
        case files
    }

    /// Why a stored history was dropped at `open()`.
    enum FreshStart: Equatable {
        case keyLost
        case otherKey
        case unreadable
    }

    /// Reads the history, or starts one; answers why an older one
    /// was dropped, nil where none was. It expires and evicts
    /// nothing: `cleanUp` does, once the settings are the user's.
    @discardableResult
    func open() throws(Unavailable) -> FreshStart? {
        opened = nil
        deleted = []
        leftovers = []
        owesIndex = false
        if let newer = vault.newerFormat() {
            throw .newerFormat(newer.format)
        }
        guard let device = device() else { throw .device }
        let stored: Data?
        do { stored = try vault.readIndex() } catch { throw .files }
        let secret: Data
        var fresh: FreshStart?
        do {
            if let kept = try keys.read() {
                secret = kept
            } else {
                let offered = Self.newSecret()
                secret = try keys.create(offered)
                // An earlier secret come back may still open it.
                fresh =
                    stored == nil || secret != offered ? nil : .keyLost
            }
        } catch {
            throw .key((error as? ClipboardKeychainError)?.status ?? 0)
        }
        let seal = ClipboardSeal(secret: secret, device: device)
        var index = ClipboardIndex()
        if let stored, fresh == nil {
            switch Self.read(stored, with: seal) {
            case .success(let read): index = read
            case .failure(.newer(let format)): throw .newerFormat(format)
            case .failure(.otherKey): fresh = .otherKey
            case .failure(.unreadable): fresh = .unreadable
            }
        }
        do {
            try vault.prepare()
            index = try settle(index, seal: seal, fresh: fresh != nil)
        } catch { throw .files }
        opened = (seal, index)
        return fresh
    }

    /// Matches the list and the files, each way. A fresh start
    /// writes its empty index first, so no crash leaves the old one.
    /// Any other open only owes the list where the disk is full, or a
    /// clear cut short would close the history (#4355).
    private func settle(
        _ stored: ClipboardIndex,
        seal: ClipboardSeal,
        fresh: Bool
    ) throws -> ClipboardIndex {
        var index = stored
        let present = try vault.blobNames()
        index.settle(present: present)
        if fresh || index != stored {
            do {
                try write(index, seal: seal)
            } catch let error where !fresh && OutOfSpace.caused(error) {
                owesIndex = true
            }
        }
        erase(present.subtracting(index.blobNames))
        return index
    }

    private static func read(
        _ file: Data,
        with seal: ClipboardSeal
    ) -> Result<ClipboardIndex, ClipboardSeal.Failure> {
        Result { () throws(ClipboardSeal.Failure) in
            let content = try seal.open(
                file,
                name: ClipboardVault.indexName,
                knows: ClipboardSeal.format
            )
            guard
                let index = try? JSONDecoder().decode(
                    ClipboardIndex.self,
                    from: content
                )
            else { throw .unreadable }
            return index
        }
    }

    private static func newSecret() -> Data {
        SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
    }

    func write(_ index: ClipboardIndex, seal: ClipboardSeal) throws {
        try vault.writeIndex(
            seal.seal(
                index.encoded(),
                name: ClipboardVault.indexName,
                format: ClipboardSeal.format
            )
        )
    }

    /// Deletes the history, favorites included, and its key, and
    /// closes, so a copy still on its way is refused. The key goes
    /// first and the contents go even if it stays. True once both
    /// are gone; until then `vault.hasHistory` stays true, and the
    /// caller owes another call.
    func deleteEverything() -> Bool {
        opened = nil
        do {
            var keyGone = true
            do { try keys.delete() } catch { keyGone = false }
            try vault.deleteContents()
            guard keyGone else {
                // The folder is the mark that the key is still owed.
                try vault.prepare()
                return false
            }
            try vault.deleteFolder()
            return true
        } catch {
            return false
        }
    }
}
