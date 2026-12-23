import Foundation
import IOKit

/// This Mac's hardware id, which the history's key is bound to
/// (`ClipboardSeal`). Never written anywhere: it names a machine.
enum ClipboardDevice {
    /// nil where the registry does not answer: the history is then
    /// unavailable, never lost.
    static func identifier() -> String? {
        let service = IOServiceGetMatchingService(
            kIOMainPortDefault,
            IOServiceMatching("IOPlatformExpertDevice")
        )
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        let id = IORegistryEntryCreateCFProperty(
            service,
            kIOPlatformUUIDKey as CFString,
            kCFAllocatorDefault,
            0
        )
        return id?.takeRetainedValue() as? String
    }
}
