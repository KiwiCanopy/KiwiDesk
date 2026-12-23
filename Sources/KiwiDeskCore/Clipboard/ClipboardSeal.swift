import CryptoKit
import Foundation

/// The sealed file shape of the clipboard history (#4167): a clear
/// header — `KWCB`, a big-endian format and a check of the key —
/// then an AES-GCM box. The header and the file's own name are
/// authenticated with it, so no file opens under another name or
/// format.
struct ClipboardSeal: Sendable {
    enum Failure: Error, Equatable {
        /// Not this shape, or damaged.
        case unreadable
        /// Sealed with another secret, or on another Mac: a copied
        /// history, not a corrupt one.
        case otherKey
        /// A newer KiwiDesk wrote it.
        case newer(format: Int)
    }

    /// The one format of the index and the blobs, so the latch,
    /// which reads the index alone, answers for both.
    /// `ClipboardFormatTests` pins its content: a changed shape
    /// takes a new number and a crossing.
    static let format = 1

    static let secretBytes = 32
    static let magic = Data("KWCB".utf8)
    private static let checkBytes = 8
    /// The magic and the format, all a newer-format read needs.
    static let formatBytes = magic.count + 2
    static let headerBytes = formatBytes + checkBytes
    /// What sealing adds: the header, the nonce and the tag.
    static let overhead = headerBytes + 12 + 16

    private let key: SymmetricKey
    private let check: Data

    /// Derives the key from the keychain's `secret` and this Mac's
    /// `device` id, so a history copied to another Mac with its
    /// keychain does not open there. `ClipboardFormatTests` pins
    /// the derivation: a change to it loses every history.
    init(secret: Data, device: String) {
        func derive(_ label: String, _ bytes: Int) -> SymmetricKey {
            HKDF<SHA256>.deriveKey(
                inputKeyMaterial: SymmetricKey(data: secret),
                salt: Data(device.utf8),
                info: Data("kiwidesk.clipboard.\(label).1".utf8),
                outputByteCount: bytes
            )
        }
        key = derive("seal", 32)
        check = derive("check", Self.checkBytes)
            .withUnsafeBytes { Data($0) }
    }

    func seal(_ content: Data, name: String, format: Int) throws -> Data {
        let header = header(format)
        let box = try AES.GCM.seal(
            content,
            using: key,
            authenticating: header + Data(name.utf8)
        )
        guard let combined = box.combined else { throw Failure.unreadable }
        return header + combined
    }

    func open(_ file: Data, name: String, knows: Int) throws(Failure) -> Data {
        guard let format = Self.format(of: file),
            file.count >= Self.overhead
        else { throw .unreadable }
        guard format <= knows else { throw .newer(format: format) }
        let header = header(format)
        guard file.prefix(Self.headerBytes) == header else {
            throw .otherKey
        }
        do {
            return try AES.GCM.open(
                AES.GCM.SealedBox(
                    combined: file.dropFirst(Self.headerBytes)
                ),
                using: key,
                authenticating: header + Data(name.utf8)
            )
        } catch {
            throw .unreadable
        }
    }

    private func header(_ format: Int) -> Data {
        let number = UInt16(clamping: format)
        return Self.magic
            + Data([UInt8(number >> 8), UInt8(number & 0xFF)]) + check
    }

    /// The format a file's first `formatBytes` name, nil where it
    /// is no sealed file.
    static func format(of file: Data) -> Int? {
        let start = Array(file.prefix(formatBytes))
        guard start.count == formatBytes, start.starts(with: magic)
        else { return nil }
        return Int(start[magic.count]) << 8 | Int(start[magic.count + 1])
    }
}
