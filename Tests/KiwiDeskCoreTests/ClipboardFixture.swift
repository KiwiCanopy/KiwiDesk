import Foundation

@testable import KiwiDeskCore

/// A key store in memory: the real keychain is the developer's
/// (`ClipboardKeychainSeamTests`). Locked, since the store calls it
/// on its own queue.
final class FakeClipboardKeys: ClipboardKeyStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var secret: Data?
    private var readFailure: OSStatus?
    private var deleteFailure: OSStatus?

    var stored: Data? { lock.withLock { secret } }
    func set(_ secret: Data?) { lock.withLock { self.secret = secret } }
    func failReads(_ status: OSStatus?) {
        lock.withLock { readFailure = status }
    }
    func failDeletes(_ status: OSStatus?) {
        lock.withLock { deleteFailure = status }
    }

    func read() throws -> Data? {
        try lock.withLock {
            if let readFailure {
                throw ClipboardKeychainError(status: readFailure)
            }
            return secret
        }
    }

    func create(_ secret: Data) throws -> Data {
        lock.withLock {
            self.secret = self.secret ?? secret
            return self.secret ?? secret
        }
    }

    func delete() throws {
        try lock.withLock {
            if let deleteFailure {
                throw ClipboardKeychainError(status: deleteFailure)
            }
            secret = nil
        }
    }
}

/// A store over a scratch folder, with its key store.
struct ClipboardDesk {
    let machine = testTemporaryDirectory.appendingPathComponent(
        "kiwi-clip-\(UUID().uuidString)"
    )
    let keys = FakeClipboardKeys()
    var vault: ClipboardVault { ClipboardVault(machineDirectory: machine) }

    func store(device: String? = "MAC-A") -> ClipboardStore {
        ClipboardStore(vault: vault, keys: keys, device: { device })
    }

    func opened() async throws -> ClipboardStore {
        let store = store()
        try await store.open()
        return store
    }

    var indexURL: URL {
        vault.history.appendingPathComponent(ClipboardVault.indexName)
    }
}

/// A fixed day, so no test reads the clock.
let clipboardNoon = Date(timeIntervalSince1970: 1_800_014_400)

func clipboardText(
    _ text: String,
    at offset: TimeInterval = 0,
    from app: String? = "com.example.editor"
) -> ClipboardCopy {
    ClipboardCopy(
        .text(text),
        date: clipboardNoon.addingTimeInterval(offset),
        sourceApp: app
    )
}
