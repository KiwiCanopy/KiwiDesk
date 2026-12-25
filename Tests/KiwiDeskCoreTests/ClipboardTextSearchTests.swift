import Foundation
import Testing

@testable import KiwiDeskCore

/// The search in a long text finds what the one in a name finds
/// (#4167), whichever script it is in and wherever a step ends.
@Suite("Clipboard text search (#4167)")
struct ClipboardTextSearchTests {
    private static let texts = [
        "Größe über Straße, naïve Cafe\u{301} und Ångström",
        "日本語のテキスト ガイド "
            + "カ\u{3099}ラス ｶﾞｽ ﾊﾟﾝ １２３ ＡＢＣ",
        "한국어 텍스트 \u{1112}\u{1161}\u{11AB}글 하나 한",
        "ok 👍🏽 👍 👨‍👩‍👧 👩 "
            + "❤️ ❤ 🇩🇪🇪🇸 end",
        "line one\r\nline two\r\n\r\nnaïve ﬁne fine İstanbul ılık",
        "नमस्ते दुनिया हिन्दी",
        "สวัสดี ชาวโลก Tiếng Việt, tiêng viêt",
    ]
    private static let queries = [
        "grosse", "GRÖSSE", "strasse", "uber", "cafe", "Café", "angstrom",
        "ガ", "カ", "ｶﾞ", "が", "パン", "ﾊﾟﾝ",
        "123", "abc", "本語",
        "한", "하", "한글", "\u{1112}\u{1161}\u{11AB}", "ㅎ", "트",
        "👍", "👍🏽", "👩", "👨‍👩‍👧",
        "❤", "❤️", "🇩🇪", "🇪🇸", "🇪",
        "fi", "istanbul", "i", "two", "nothing here",
        "नमस्ते", "हिन्दी", "สวัสดี",
        "tieng viet", " end ", "  ",
    ]

    /// The one difference known is left out: `String` finds a typed
    /// "ﬁ" ligature in "fé", which is no match.
    ///
    /// `String`'s own search, as in the names of KiwiHub's other
    /// sides, is what counts; the range too.
    @Test("Every script is found as in a name", arguments: texts)
    func parity(_ text: String) throws {
        #expect(!text.isEmpty)
        var hits = 0
        for query in Self.queries {
            let want = JumpSearch.nameMatch(query, in: text)?.range
            if want != nil { hits += 1 }
            // Each step length moves where a step ends.
            for step in 1...12 {
                let got = try ClipboardTextSearch(query, step: step)
                    .firstMatch(in: text)
                #expect(got == want, "\(query) in steps of \(step)")
            }
        }
        #expect(hits > 1)
    }

    @Test("A match far into a long text keeps its place")
    func long() throws {
        let fillers = [
            "lorem ipsum ", "Größe ", "日本語 ", "👩‍👧 ",
        ]
        for filler in fillers {
            let head = String(repeating: filler, count: 20_000)
            let text = head + "Kíwi end"
            #expect(text.utf8.count > ClipboardTextSearch.step)
            let range = try #require(
                try ClipboardTextSearch("KIWI").firstMatch(in: text)
            )
            #expect(String(text[range]) == "Kíwi")
            #expect(text[..<range.lowerBound] == head[...])
        }
    }

    @Test("A cancelled task ends the search inside one text")
    func cancelled() async {
        let text = String(repeating: "word ", count: 20_000)
        #expect(text.utf8.count > ClipboardTextSearch.step)
        let search = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try ClipboardTextSearch("kiwi").firstMatch(in: text)
        }
        await #expect(throws: CancellationError.self) {
            _ = try await search.value
        }
    }
}
