import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Sizes follow the app's language, never the Mac's (#4320).
@Suite("Localized byte count", .tags(.census))
@MainActor
struct LocalizedByteCountTests {
    /// French has its own unit and decimal mark, so no Mac's language
    /// passes both.
    @Test("a download is measured in the app's language")
    func downloadSizes() {
        defer { LocalizationManager.shared.select("en") }
        for (locale, done, whole) in [
            ("en", "3.4 MB", "12.3 MB"), ("fr", "3,4 Mo", "12,3 Mo"),
        ] {
            LocalizationManager.shared.select(locale)
            let text = UpdateWindowFooter.downloadText(3_400_000, 12_300_000)
                .replacing(/\s/, with: " ")
            #expect(text.contains(done), "\(locale): \(text)")
            #expect(text.contains(whole), "\(locale): \(text)")
        }
    }

    /// The older `ByteCountFormatter` takes no locale at all.
    @Test("one door formats bytes")
    func oneFormatterInTheTree() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        let homes = try SourceScan.censusSources(under: root)
            .filter {
                let text = SourceScan.stripComments(
                    try String(contentsOf: $0, encoding: .utf8)
                )
                return text.contains("ByteCountFormatter")
                    || text.contains("ByteCountFormatStyle(")
                    || text.contains(".byteCount(")
            }
            .map(\.lastPathComponent)
        #expect(homes == ["LocalizedByteCount.swift"])
    }
}
