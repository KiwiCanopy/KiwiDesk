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
            + "カ\u{3099}ラス パン １２３ ＡＢＣ",
        // Half-width marks send a whole step to `String`.
        "半角 ｶﾞｽ ﾊﾟﾝ カ 本語 123",
        "한국어 텍스트 \u{1112}\u{1161}\u{11AB}글 하나 한",
        "ok 👍🏽 👍 👨‍👩‍👧 👩 "
            + "❤️ ❤ 🇩🇪🇪🇸 end",
        "👍 before 👍🏽, 🇩🇪🇩🇪🇪🇸🇪🇸",
        "line one\r\nline two\r\n\r\nnaïve ﬁne fine İstanbul ılık",
        "नमस्ते दुनिया हिन्दी",
        "สวัสดี ชาวโลก Tiếng Việt, tiêng viêt",
    ]
    private static let queries = [
        "grosse", "GRÖSSE", "strasse", "uber", "cafe", "Café", "angstrom",
        "ガ", "カ", "ｶﾞ", "が", "パン", "ﾊﾟﾝ",
        "123", "abc", "本語",
        "한", "하", "한글", "\u{1112}\u{1161}\u{11AB}", "ㅎ", "트",
        // 👍🏻 is in no text: `String` finds it in the other tones.
        "👍", "👍🏽", "👍🏻", "👩", "👨‍👩‍👧",
        "❤", "❤️", "🇩🇪", "🇪🇸", "🇪",
        "fi", "istanbul", "i", "two", "nothing here",
        "नमस्ते", "हिन्दी", "สวัสดี",
        "tieng viet", " end ", "  ",
    ]

    /// The one difference known is left out: `String` finds a typed
    /// "ß" in "s한", a "ﬁ" in "fé" and a "क्ष" in a "क" that has
    /// more behind it, which are no matches.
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

    /// `NSString` proposes the क in each "कि", and `String` refuses
    /// them all.
    @Test("Many half characters are found past, in few looks")
    func refusals() throws {
        let text = String(repeating: "कि ", count: 5_000) + "क end"
        #expect(text.utf16.count < ClipboardTextSearch.step)
        var looks = 0
        let finder = ClipboardTextSearch("क", check: { looks += 1 })
        let range = try finder.firstMatch(in: text)
        #expect(range != nil)
        #expect(range == JumpSearch.nameMatch("क", in: text)?.range)
        #expect(looks == 1 + ClipboardTextSearch.refusals)
    }

    @Test("A search can end between two steps and inside one")
    func stops() {
        struct Stop: Error {}
        let plain = String(repeating: "word ", count: 40_000)
        let half = String(repeating: "कि ", count: 5_000)
        for (query, text) in [("kiwi", plain), ("क", half)] {
            var looks = 0
            let finder = ClipboardTextSearch(query) {
                looks += 1
                if looks == 3 { throw Stop() }
            }
            #expect(throws: Stop.self) {
                _ = try finder.firstMatch(in: text)
            }
            #expect(looks == 3)
        }
    }

    @Test("A short text takes the quick way too")
    func short() throws {
        let text = String(repeating: "word ", count: 400)
        var looks = 0
        let finder = ClipboardTextSearch("kiwi", check: { looks += 1 })
        #expect(try finder.firstMatch(in: text) == nil)
        #expect(looks == 1)
    }

    @Test("A cancelled task ends the search")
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
