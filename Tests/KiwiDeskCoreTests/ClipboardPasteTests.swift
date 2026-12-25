import AppKit
import Carbon.HIToolbox
import Testing

@testable import KiwiDeskCore

/// A pick and the ⌘V after it (#4167): any doubt presses nothing.
@Suite("Clipboard paste (#4167)")
@MainActor
struct ClipboardPasteTests {
    private let target = ClipboardPasteTarget(pid: 501)

    private func picked(_ bench: ClipboardBench) async throws
        -> ClipboardWrite?
    {
        await bench.recorder.start(bench.settings)
        bench.copy("kiwi")
        await bench.tick()
        bench.copy("later")
        await bench.tick()
        let id = try #require(try await bench.items().last?.id)
        guard case .written(let write) = await bench.recorder.pick(id)
        else { return nil }
        return write
    }

    @Test("A paste waits, then presses once")
    func presses() async throws {
        let bench = ClipboardBench()
        let write = try #require(try await picked(bench))
        #expect(await bench.recorder.paste(write, into: target) == .pressed)
        #expect(bench.pasteSteps == ["wait", "press"])
    }

    /// Each arm changes during the wait, so asking before it is red.
    @Test(
        "What changes during the wait stops the press",
        arguments: [
            ClipboardPasteOutcome.Reason.noAccessibility, .ownWindow,
            .appChanged, .clipboardChanged,
        ]
    )
    func stops(_ reason: ClipboardPasteOutcome.Reason) async throws {
        let bench = ClipboardBench()
        let write = try #require(try await picked(bench))
        bench.whileHandingOver = { [unowned bench] in
            switch reason {
            case .noAccessibility: bench.isTrusted = false
            case .ownWindow: bench.ownWindowHasKeys = true
            case .appChanged: bench.frontPID = 502
            case .clipboardChanged: bench.copy("newer")
            case .notPressed: break
            }
        }
        let outcome = await bench.recorder.paste(write, into: target)
        #expect(outcome == .copied(reason))
        #expect(bench.pasteSteps == ["wait"])
        #expect(
            bench.board.string(forType: .string)
                == (reason == .clipboardChanged ? "newer" : "kiwi")
        )
    }

    @Test("No app in front at the open is no target, even later")
    func noTarget() async throws {
        let bench = ClipboardBench()
        let write = try #require(try await picked(bench))
        bench.frontPID = nil
        #expect(
            await bench.recorder.paste(write, into: nil)
                == .copied(.appChanged)
        )
    }

    @Test("A press macOS makes no event for is reported")
    func notPressed() async throws {
        let bench = ClipboardBench()
        let write = try #require(try await picked(bench))
        bench.pressWorks = false
        #expect(
            await bench.recorder.paste(write, into: target)
                == .copied(.notPressed)
        )
    }

    @Test("A password field does not stop a paste")
    func secureInput() async throws {
        let bench = ClipboardBench()
        let write = try #require(try await picked(bench))
        bench.isSecure = true
        #expect(await bench.recorder.paste(write, into: target) == .pressed)
    }

    @Test("A plain pick leaves the formatting behind")
    func plain() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        let rtf = NSPasteboard.PasteboardType.rtf
        bench.board.clearContents()
        bench.board.setString("kiwi", forType: .string)
        bench.board.setData(Data("{\\rtf1 kiwi}".utf8), forType: rtf)
        await bench.tick()
        let item = try #require(try await bench.items().first)
        #expect(item.hasFormatting)
        _ = await bench.recorder.pick(item.id)
        #expect(bench.board.data(forType: rtf) != nil)
        _ = await bench.recorder.pick(item.id, plain: true)
        #expect(bench.board.data(forType: rtf) == nil)
        #expect(bench.board.string(forType: .string) == "kiwi")
        await bench.tick()
        #expect(try await bench.items() == [item])
    }

    @Test("A pick of what is gone leaves the pasteboard alone")
    func gone() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        bench.copy("kiwi")
        #expect(await bench.recorder.pick(UUID()) == .gone)
        #expect(bench.board.string(forType: .string) == "kiwi")
    }

    @Test("A closed history never calls an item gone")
    func closed() async throws {
        #expect(await ClipboardBench().recorder.pick(UUID()) == .notOpen)
    }

    /// The layouts macOS ships, installed or not.
    @Test(
        "V is found where ⌘ has it",
        arguments: [("US", 9), ("Dvorak", 47), ("DVORAK-QWERTYCMD", 9)]
    )
    func layouts(_ name: String, _ code: UInt32) throws {
        let filter =
            [kTISPropertyInputSourceID: "com.apple.keylayout." + name]
            as CFDictionary
        let list =
            TISCreateInputSourceList(filter, true)?.takeRetainedValue()
            as? [TISInputSource]
        let source = try #require(list?.first)
        #expect(LayoutKeyGlyph.commandKeyCode(for: "v", on: source) == code)
    }

    @Test("⌘V follows the layout, and is marked as KiwiDesk's")
    func shortcut() {
        let dvorak = PasteKeyPress.shortcut { $0 == "v" ? 47 : nil }
        #expect(dvorak.key == 47)
        #expect(PasteKeyPress.shortcut { _ in nil }.key == 9)
        let events = DesktopKeyPress.events(for: dvorak)
        #expect(events.map(\.type) == [.keyDown, .keyUp])
        #expect(events.allSatisfy { $0.flags == .maskCommand })
        #expect(events.allSatisfy(DesktopKeyPress.posted))
    }
}
