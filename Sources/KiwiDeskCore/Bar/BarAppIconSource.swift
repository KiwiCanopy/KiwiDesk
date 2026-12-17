import Foundation

/// App icon rendering source for bars (#294). A synthesized
/// "tinted" source was built and stripped: the app's own icon
/// follows the system-wide Icon & widget style, and styled
/// variants as separate choices are unreachable via public API.
public enum BarAppIconSource: String, Sendable, Codable, CaseIterable {
    /// The app's native image as macOS provides it (default).
    case appImage = "app_image"
    /// Monochrome ligature glyph from vendored App Font, falling back to icon.
    case appFont = "app_font"
}
