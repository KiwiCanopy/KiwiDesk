import Testing

@testable import KiwiDesk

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
}
