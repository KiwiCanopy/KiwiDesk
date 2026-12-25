import CryptoKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// The stored shapes (#4167). Each literal here is what a released
/// build wrote: a red means a change would drop every history, so
/// bump the format and cross the old one, never edit the literal.
@Suite("Clipboard stored format (#4167)")
struct ClipboardFormatTests {
    private let seal = ClipboardSeal(
        secret: Data(repeating: 7, count: 32),
        device: "MAC-A"
    )

    @Test("Format 1's index content still decodes, and encodes alike")
    func indexContent() throws {
        #expect(ClipboardSeal.format == 1)
        let stored = """
            {"items":[{"blobs":[{"bytes":42,"name":"N","role":"original",\
            "type":"public.utf8-plain-text"},{"bytes":43,"name":"P",\
            "role":"preview","type":"public.png"}],"date":1000,\
            "digest":"AQI=","favorite":true,"files":["file:///tmp/a"],\
            "id":"E621E1F8-C36C-495A-93FC-0C247A3E6E5F","kind":"text",\
            "preview":"line","source_app":"com.example"}]}
            """
        let index = try JSONDecoder().decode(
            ClipboardIndex.self,
            from: Data(stored.utf8)
        )
        let item = try #require(index.items.first)
        #expect(item.date == Date(timeIntervalSinceReferenceDate: 1000))
        #expect(item.isFavorite)
        #expect(item.sourceApp == "com.example")
        #expect(item.blob(.preview)?.name == "P")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        #expect(
            String(decoding: try encoder.encode(index), as: UTF8.self)
                == stored
        )
        #expect(
            ClipboardKind.allCases.map(\.rawValue)
                == ["text", "image", "files"]
        )
    }

    @Test("A formatted text's files keep their stored names")
    func formatting() throws {
        let stored = """
            {"items":[{"blobs":[{"bytes":42,"name":"N","role":"original",\
            "type":"public.utf8-plain-text"},{"bytes":43,"name":"R",\
            "role":"formatting","type":"public.rtf"},{"bytes":44,\
            "name":"H","role":"formatting","type":"public.html"}],\
            "date":1000,"digest":"AQI=","favorite":false,"files":[],\
            "id":"E621E1F8-C36C-495A-93FC-0C247A3E6E5F","kind":"text",\
            "preview":"line"}]}
            """
        let index = try JSONDecoder().decode(
            ClipboardIndex.self,
            from: Data(stored.utf8)
        )
        let item = try #require(index.items.first)
        #expect(item.blob(.original)?.name == "N")
        #expect(item.formattingBlobs.map(\.name) == ["R", "H"])
        #expect(
            item.formattingBlobs.map(\.type) == ClipboardCopy.formattingTypes
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        #expect(
            String(decoding: try encoder.encode(index), as: UTF8.self)
                == stored
        )
    }

    /// `printf 'textkiwi' | shasum -a 256`: another digest and no
    /// stored text is found again.
    @Test("A text's stored digest is fixed, whatever its formatting")
    func digest() {
        let html = ClipboardFormatting(
            type: "public.html",
            data: Data("<b>kiwi</b>".utf8)
        )
        for formatting in [[], [html]] {
            let digest = clipboardText("kiwi").formatted(formatting).digest
            #expect(
                digest.map { String(format: "%02x", $0) }.joined()
                    == "cc81d5c4863cc3bd9c0e23ef2646838c"
                    + "6b849cf585288e67947ee762797dc250"
            )
        }
    }

    /// Computed outside this suite (RFC 5869 over the same inputs),
    /// so the derivation and its labels are pinned, not restated.
    @Test("The key check a secret and a Mac derive is fixed")
    func derivation() throws {
        let file = try seal.seal(Data(), name: "index", format: 1)
        let check = file.dropFirst(6).prefix(8)
            .map { String(format: "%02x", $0) }.joined()
        #expect(check == "fadd0d3fb5401327")
        let box = try #require(
            Data(
                base64Encoded: "S1dDQgAB+t0NP7VAEycAAQIDBAUGBwgJCgvViwNF"
                    + "X+GpmN/+IEcZP+q8tXJ1gQ=="
            )
        )
        #expect(
            try seal.open(box, name: "index", knows: 1)
                == Data("kiwi".utf8)
        )
    }

    @Test("A file opens only whole, under its own name and key")
    func opens() throws {
        let content = Data("secret".utf8)
        let file = try seal.seal(content, name: "a", format: 1)
        #expect(file.count == content.count + ClipboardSeal.overhead)
        #expect(file.range(of: content) == nil)
        #expect(try seal.open(file, name: "a", knows: 1) == content)
        #expect(throws: ClipboardSeal.Failure.unreadable) {
            try seal.open(file, name: "b", knows: 1)
        }
        var damaged = file
        damaged[damaged.count - 1] ^= 1
        #expect(throws: ClipboardSeal.Failure.unreadable) {
            try seal.open(damaged, name: "a", knows: 1)
        }
        for short in [Data(), Data("KWCB".utf8), file.prefix(20)] {
            #expect(throws: ClipboardSeal.Failure.unreadable) {
                try seal.open(short, name: "a", knows: 1)
            }
        }
    }

    @Test("Another secret, another Mac and a newer format are told apart")
    func toldApart() throws {
        let file = try seal.seal(Data(), name: "a", format: 1)
        let others = [
            ClipboardSeal(
                secret: Data(repeating: 8, count: 32),
                device: "MAC-A"
            ),
            ClipboardSeal(
                secret: Data(repeating: 7, count: 32),
                device: "MAC-B"
            ),
        ]
        for other in others {
            #expect(throws: ClipboardSeal.Failure.otherKey) {
                try other.open(file, name: "a", knows: 1)
            }
        }
        let newer = try seal.seal(Data(), name: "a", format: 300)
        #expect(ClipboardSeal.format(of: newer) == 300)
        #expect(throws: ClipboardSeal.Failure.newer(format: 300)) {
            try others[0].open(newer, name: "a", knows: 1)
        }
    }
}
