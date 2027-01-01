import Foundation

@testable import KiwiDeskCore

/// A key store in memory: the real keychain is the developer's
/// (`ClipboardKeychainSeamTests`). Locked, since the store calls it
/// on its own queue.
final class FakeClipboardKeys: ClipboardKeyStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var secret: Data?
    private var readFailure: OSStatus?
    private var missesNextRead = false
    private var deleteFailure: OSStatus?
    private var readCount = 0

    /// How often it was asked for, each a possible prompt.
    var reads: Int { lock.withLock { readCount } }
    var stored: Data? { lock.withLock { secret } }
    func set(_ secret: Data?) { lock.withLock { self.secret = secret } }
    func failReads(_ status: OSStatus?) {
        lock.withLock { readFailure = status }
    }
    /// The next read finds nothing: another instance adds its key
    /// between the read and the create.
    func missNextRead() { lock.withLock { missesNextRead = true } }
    func failDeletes(_ status: OSStatus?) {
        lock.withLock { deleteFailure = status }
    }

    func read() throws -> Data? {
        try lock.withLock {
            readCount += 1
            if let readFailure {
                throw ClipboardKeychainError(status: readFailure)
            }
            defer { missesNextRead = false }
            return missesNextRead ? nil : secret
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

/// What the vault asks before each write: nothing, until a test fills
/// the disk. Deleting always works, as on a real one.
final class FakeClipboardDisk: @unchecked Sendable {
    private let lock = NSLock()
    private var failure: (any Error)?
    private var hasRoom: @Sendable () -> Bool = { false }
    private var markFailure: (any Error)?

    /// Writes fail until `free`, or while `hasRoom` says no.
    func fill(
        with error: any Error = CocoaError(.fileWriteOutOfSpace),
        until hasRoom: @escaping @Sendable () -> Bool = { false }
    ) {
        lock.withLock {
            failure = error
            self.hasRoom = hasRoom
        }
    }
    func free() { lock.withLock { failure = nil } }

    /// What macOS says of a folder it cannot leave out of Time
    /// Machine on a full disk, measured on a 40 MB image (#4355).
    func refuseMark() {
        let cause = NSError(domain: NSOSStatusErrorDomain, code: -20)
        let error = CocoaError(
            .fileWriteUnknown,
            userInfo: [NSUnderlyingErrorKey: cause]
        )
        lock.withLock { markFailure = error }
    }

    func checkMark() throws {
        if let error = lock.withLock({ markFailure }) { throw error }
    }

    func check() throws {
        let (failure, hasRoom) = lock.withLock { (failure, hasRoom) }
        if let failure, !hasRoom() { throw failure }
    }
}

/// A store over a scratch folder, with its key store.
struct ClipboardDesk {
    let machine = testTemporaryDirectory.appendingPathComponent(
        "kiwi-clip-\(UUID().uuidString)"
    )
    let keys = FakeClipboardKeys()
    let disk = FakeClipboardDisk()
    var vault: ClipboardVault {
        var vault = ClipboardVault(machineDirectory: machine)
        vault.beforeWrite = { [disk] in try disk.check() }
        let exclude = vault.exclude
        vault.exclude = { [disk] in
            try disk.checkMark()
            try exclude($0)
        }
        return vault
    }

    func store(device: String? = "MAC-A") -> ClipboardStore {
        ClipboardStore(vault: vault, keys: keys, device: { device })
    }

    func opened() async throws -> ClipboardStore {
        let store = store()
        try await store.open()
        return store
    }

    /// Every file and folder below the machine folder, by its path
    /// there, a file with its bytes.
    func files() -> [String: Data] {
        let paths = FileManager.default.subpaths(atPath: machine.path) ?? []
        return Dictionary(
            uniqueKeysWithValues: paths.map {
                let url = machine.appendingPathComponent($0)
                return ($0, (try? Data(contentsOf: url)) ?? Data())
            }
        )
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
