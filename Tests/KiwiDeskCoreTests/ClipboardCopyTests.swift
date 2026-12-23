import Foundation
import Testing

@testable import KiwiDeskCore

@Suite("Clipboard copy (#4167)")
struct ClipboardCopyTests {
    @Test("The preview is the first line, single-spaced and capped")
    func previewLine() {
        #expect(
            ClipboardCopy.previewLine(of: "\n  one\t two \nthree") == "one two"
        )
        #expect(ClipboardCopy.previewLine(of: " \n ").isEmpty)
        let long = String(repeating: "x", count: 5_000)
        #expect(
            ClipboardCopy.previewLine(of: long).count
                == ClipboardCopy.previewLimit
        )
    }

    @Test("Extending or trimming is one text at the other's start or end")
    func extendsOrTrims() {
        #expect(ClipboardCopy.extendsOrTrims("hello", "hello world"))
        #expect(ClipboardCopy.extendsOrTrims("hello world", "world"))
        #expect(!ClipboardCopy.extendsOrTrims("ell", "hello"))
        #expect(!ClipboardCopy.extendsOrTrims("hello", "help"))
        #expect(!ClipboardCopy.extendsOrTrims("", "hello"))
    }

    @Test("A digest tells kinds, contents and file lists apart")
    func digests() {
        func digest(_ content: ClipboardCopy.Content) -> Data {
            ClipboardCopy(content, date: clipboardNoon, sourceApp: nil).digest
        }
        let a = URL(fileURLWithPath: "/clip/a")
        let b = URL(fileURLWithPath: "/clip/b")
        let png = Data("x".utf8)
        let all = [
            digest(.text("x")), digest(.text("y")),
            digest(.image(png, type: "public.png", preview: nil)),
            digest(.files([a])), digest(.files([a, b])),
            digest(.files([b, a])),
        ]
        #expect(Set(all).count == all.count)
        // A preview is derived, so it never makes a copy new.
        #expect(
            digest(.image(png, type: "public.png", preview: png)) == all[2]
        )
    }
}
