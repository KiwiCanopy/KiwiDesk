import Foundation
import Security

/// Where the history's secret is kept. Every call may block on
/// another process, so the store alone calls it, on its own queue.
protocol ClipboardKeyStoring: Sendable {
    /// The secret, nil only where there is none. A locked keychain
    /// or a refused prompt throws: the history is then unavailable,
    /// never lost.
    func read() throws -> Data?
    /// Stores `secret` and answers the one now stored, which is an
    /// earlier one where there was one.
    func create(_ secret: Data) throws -> Data
    /// Removes it; none there is no failure.
    func delete() throws
}

struct ClipboardKeychainError: Error, Equatable {
    let status: OSStatus
}

/// The login keychain's half (#4167). The keychain's own "this
/// device only" class needs an entitlement KiwiDesk's signature does
/// not carry (`errSecMissingEntitlement`, macOS 27.3, 2026-12-23).
/// The item is not synchronizable, so iCloud never carries it.
struct ClipboardKeychain: ClipboardKeyStoring {
    static let service = "KiwiDesk Clipboard History"

    /// Names the store: a test desk must never read or delete the
    /// key of the folder a normal launch uses.
    let account: String

    /// `machineDirectory` exists by now (`KiwiCore.resolveDirectories`):
    /// a missing folder's symlinks do not resolve, and would name
    /// another account.
    init(machineDirectory: URL) {
        let folder = Self.path(machineDirectory)
        account =
            folder == Self.path(MachineLocation.defaultDirectory)
            ? "history" : folder
    }

    private static func path(_ url: URL) -> String {
        url.standardizedFileURL.resolvingSymlinksInPath().path
    }

    private var item: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: Self.service,
            kSecAttrAccount: account,
        ]
    }

    func read() throws -> Data? {
        var query = item
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var found: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = found as? Data else {
            throw ClipboardKeychainError(status: status)
        }
        return data
    }

    func create(_ secret: Data) throws -> Data {
        var query = item
        query[kSecValueData] = secret
        let status = SecItemAdd(query as CFDictionary, nil)
        if status == errSecDuplicateItem, let stored = try read() {
            return stored
        }
        guard status == errSecSuccess else {
            throw ClipboardKeychainError(status: status)
        }
        return secret
    }

    func delete() throws {
        let status = SecItemDelete(item as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound
        else { throw ClipboardKeychainError(status: status) }
    }
}
