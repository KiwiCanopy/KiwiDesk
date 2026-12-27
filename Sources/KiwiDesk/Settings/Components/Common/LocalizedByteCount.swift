import Foundation
import KiwiDeskCore

/// A size in the APP's language, never the Mac's, as `LocalizedList`
/// is (#4320): 1,000,000 bytes to a megabyte. The one place this
/// tree formats bytes (`LocalizedByteCountTests`).
enum LocalizedByteCount {
    @MainActor
    static func string(
        _ bytes: Int64,
        in units: ByteCountFormatStyle.Units = .all
    ) -> String {
        bytes.formatted(
            ByteCountFormatStyle(
                style: .file,
                allowedUnits: units,
                locale: Locale(
                    identifier:
                        LocalizationManager.shared.effectiveLocale ?? "en"
                )
            )
        )
    }
}
