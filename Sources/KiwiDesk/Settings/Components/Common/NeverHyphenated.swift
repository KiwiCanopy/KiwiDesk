import KiwiDeskCore
import SwiftUI

extension View {
    /// Keeps a short line's words whole on every Mac: macOS hyphenates
    /// by the SYSTEM's language, so a German Mac split "Kiwi-Desk"
    /// whatever the app's own language was (#4152). English turns it
    /// off, measured on macOS 27.3; Chinese, Japanese and Korean keep
    /// their own line breaks and glyphs.
    @MainActor func neverHyphenated() -> some View {
        let code = LocalizationManager.shared.effectiveLocale ?? "en"
        let breaksItsOwnWay = ["ja", "ko", "zh"].contains {
            code.hasPrefix($0)
        }
        return typesettingLanguage(
            .init(languageCode: .english),
            isEnabled: !breaksItsOwnWay
        )
    }
}
