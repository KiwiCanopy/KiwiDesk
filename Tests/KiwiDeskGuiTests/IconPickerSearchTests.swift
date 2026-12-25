import AppKit
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Return's pick and the Recents kept by the icon picker (#4152).
@Suite("Icon picker search and recents (#4152)")
@MainActor
struct IconPickerSearchTests {
    @Test("Return takes the first result the popover draws")
    func firstResult() throws {
        // No symbol's own name, which would lead the results.
        let word = "keyboa"
        let listed = try #require(
            IconCatalog.symbols.first { $0.matches(word) }
        )
        #expect(
            IconPicker.firstResult(word, symbolsOnly: true) == listed.glyph
        )
        // One character is text first, where the caller takes text.
        #expect(IconPicker.firstResult("7", symbolsOnly: false) == "7")
        #expect(IconPicker.firstResult("  ", symbolsOnly: false) == nil)
        #expect(IconPicker.firstResult("zzzzqq", symbolsOnly: false) == nil)
        // A symbol's own name reaches past the curated list.
        let raw = "waveform.path.ecg.rectangle.fill"
        #expect(!IconCatalog.symbols.contains { $0.glyph == raw })
        #expect(IconPicker.firstResult(raw, symbolsOnly: true) == raw)
    }

    @Test("an emoji match is no result where only symbols are offered")
    func symbolsAlone() throws {
        let emoji = try #require(
            IconCatalog.emoji.first { choice in
                choice.glyph.count == 1
                    && !IconCatalog.symbols.contains {
                        $0.matches(choice.glyph)
                    }
            }
        )
        #expect(IconPicker.firstResult(emoji.glyph, symbolsOnly: true) == nil)
    }

    @Test("Recents keeps the last pick first, once, in three rows")
    func recents() {
        var list: [String] = []
        for index in 0..<40 { list = IconCatalog.noting("\(index)", in: list) }
        #expect(list.count == 3 * IconCatalog.recentsShown)
        #expect(list.first == "39")
        list = IconCatalog.noting("30", in: list)
        #expect(list.first == "30")
        #expect(list.filter { $0 == "30" }.count == 1)
        #expect(list.count == 3 * IconCatalog.recentsShown)
    }

    /// The field in the 340 pt popover, less its insets and Clear.
    @Test("the search field's prompt fits in every catalog")
    func promptFits() {
        defer { LocalizationManager.shared.select("en") }
        let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let locales = LocaleCatalog.availableLocales() + ["en"]
        #expect(locales.count > 1)
        for locale in locales {
            LocalizationManager.shared.select(locale)
            let prompt = L("icon_picker.search.placeholder", "Search icons")
            let width = (prompt as NSString)
                .size(withAttributes: [.font: font]).width
            #expect(width > 0)
            #expect(width <= 250, "\(locale): “\(prompt)” is \(width) pt")
        }
    }

    @Test("a search that finds nothing names the SF Symbol route")
    func noMatchLine() throws {
        let picker = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/Icons/"
                        + "IconPicker.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(picker.contains("specialResultsnoMatchgridSection("))
        #expect(
            picker.contains(
                "ifSelf.firstResult(search,symbolsOnly:symbolsOnly)==nil{"
                    + "Text(L(\"icon_picker.no_match\","
            )
        )
    }
}
