import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A colour row shows its words whole in every catalog (#4152): cut
/// text never widens a page, so `EveryPageFitsTests` cannot see it.
/// Main-actor spend: a few unhosted measures per catalog.
@Suite("Color rows show their words whole (#4152)", .tags(.census))
@MainActor
struct ColorRowFitTests {
    /// Every colour row's name, by its key and English.
    static func names() throws -> [(key: String, english: String)] {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Colors"
            )
        let pattern =
            /HexColorField\(\s*label: L\(\s*"([^"]+)",\s*"([^"]+)"/
        var out: [(key: String, english: String)] = []
        for file in try SourceScan.censusSources(under: root) {
            let source = try String(contentsOf: file, encoding: .utf8)
            let found = source.matches(of: pattern)
            #expect(
                found.count == source.occurrences(of: "HexColorField("),
                "\(file.lastPathComponent) names a color some other way"
            )
            out += found.map { (String($0.1), String($0.2)) }
        }
        return out
    }

    @Test("a color's name fits its two lines")
    func namesFit() throws {
        defer { LocalizationManager.shared.select("en") }
        let keys = try Self.names()
        #expect(keys.count > 14)
        let width = SettingsMetrics.colorLabelColumn
        let room = Self.height("X\nX", width: width)
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            for (key, english) in keys {
                let name = L(key, english)
                #expect(
                    Self.height(name, width: width) <= room + 0.5,
                    "\(code) \(key): \(name)"
                )
                #expect(
                    PageFit.widestWord(of: name, .body) <= width,
                    "\(code) \(key) breaks a word: \(name)"
                )
            }
        }
    }

    private static func height(_ text: String, width: CGFloat) -> CGFloat {
        NSHostingController(rootView: Text(text).neverHyphenated())
            .sizeThatFits(in: CGSize(width: width, height: 999)).height
    }

    @Test("a well's own words fit its field")
    func fieldWordsFit() {
        defer { LocalizationManager.shared.select("en") }
        // The rounded border's insets at both ends.
        let room = SettingsMetrics.colorHexColumn - 14
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            for word in [
                L("color_field.hex.automatic", "Automatic"),
                L("color_field.no_color", "No Color"),
            ] {
                let width = PageFit.natural(
                    Text(word).font(.system(.caption, design: .monospaced))
                )
                #expect(width > 10 && width <= room, "\(code) \(word)")
            }
        }
    }

    /// The drawn row wraps a long name instead of cutting it. Measured
    /// against the name itself, never a short-named row: that one is as
    /// tall as its hex field, whose height varies between runs (#4406).
    @Test("a row is as tall as its long name")
    func rowWraps() {
        let name = "Windows that are not in focus"
        let width = SettingsMetrics.colorLabelColumn
        let whole = Self.height(name, width: width)
        #expect(whole > Self.height("X", width: width) * 1.5)
        let row = NSHostingView(
            rootView: HexColorField(label: name, hex: .constant("#FF0000"))
                .environmentObject(LocalizationManager.shared)
        ).fittingSize.height
        #expect(row >= whole - 0.5, "row \(row), name \(whole)")
    }
}
