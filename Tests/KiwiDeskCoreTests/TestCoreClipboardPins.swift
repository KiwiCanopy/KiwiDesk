import AppKit
import Foundation

@testable import KiwiDeskCore

/// `makeTestCore`'s clipboard pins (#4167): live, a recorder a
/// suite started would read the developer's own pasteboard and
/// keychain. It gets an empty pasteboard of its own, no timer and a
/// key store that holds nothing.
@MainActor
func pinClipboard(_ core: KiwiCore) {
    core.clipboard.store = ClipboardStore(
        vault: core.clipboardVault,
        keys: NoClipboardKeys(),
        device: { nil }
    )
    core.clipboard.machine = ClipboardMachine(
        pasteboard: ClipboardPasteboard(
            name: NSPasteboard.Name("kiwi-test-\(UUID().uuidString)")
        ),
        deniesReads: { _ in false },
        frontApp: { nil },
        isSecureInput: { false },
        now: { Date(timeIntervalSince1970: 1_800_000_000) },
        settle: {},
        frontPID: { nil },
        ownWindowHasKeys: { false },
        canPressKeys: { false },
        handOver: {},
        pressPaste: { false },
        every: { _, _ in ClipboardMachine.Timer(cancel: {}) }
    )
}

private struct NoClipboardKeys: ClipboardKeyStoring {
    func read() throws -> Data? { nil }
    func create(_ secret: Data) throws -> Data { secret }
    func delete() throws {}
}
