import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A ⌘ number shows only while its press acts (#4274).
@Suite("KiwiHub shows a ⌘ number where it acts (#4274)")
@MainActor
struct JumpNumberActsTests {
    private typealias Held = NSEvent.ModifierFlags

    private func input(_ held: Held, stale: Held = []) -> JumpInput {
        let input = JumpInput()
        input.pressedModifiers = held
        input.opener.latch(stale)
        input.pickModifiers = held.subtracting(stale)
        return input
    }

    private static let beside: [Held] = [
        .shift, .option, .control, [.shift, .option],
    ]

    @Test("the View side numbers its items under ⌘ alone")
    func view() {
        func shows(_ held: Held, naming: Bool = false) -> Bool {
            var list = JumpScopeModelTests.viewList()
            list.select(list.items(.layout)[0].pick)
            return JumpViewSide(
                list: list,
                settings: TilingSettings(),
                input: input(held),
                layer: JumpLayerKeys(),
                isNaming: naming,
                onApply: { _ in },
                onHover: { _ in },
                onHoverEnd: { _ in }
            ).showsNumber(.layout, 0)
        }
        #expect(shows(.command))
        #expect(!shows([]))
        for other in Self.beside {
            #expect(!shows(other.union(.command)))
        }
        // The profile's name field keeps the digits.
        #expect(!shows(.command, naming: true))
    }

    @Test("the model hands the inputs a pick's own keys")
    func modelHandsPickKeys() {
        let model = JumpRowRenderCountTests.model()
        model.latchOpener([.option])
        model.noteModifiers([.option, .command])
        #expect(model.input.pickModifiers == .command)
        #expect(model.input.number(on: .windows) == .quick(0, moveHere: false))
        // Let go and pressed again, ⌥ counts.
        model.noteModifiers(.command)
        model.noteModifiers([.option, .command])
        #expect(model.input.number(on: .windows) == .quickSwap(0))
    }

    @Test("a window row's number goes under ⌃⌘, an app row's under more")
    func windowRows() throws {
        let model = JumpModel(
            snapshot: JumpSnapshot(
                entries: [JumpListTests.row(1, "Mail", "Inbox")],
                here: "1",
                hereIcon: nil
            ),
            candidates: [
                JumpAppCandidate(
                    bundleID: "app.test.mailbox",
                    name: "Mailbox",
                    running: false
                )
            ],
            icons: [:],
            rowCap: 8
        )
        model.query = "Mail"
        func digits(_ held: Held) -> [String?] {
            model.noteModifiers(held)
            return model.drawnRows().map {
                switch $0 {
                case .window(let row): row.digit
                case .app(let row): row.digit
                case .more: nil
                }
            }
        }
        #expect(digits(.command) == ["⌘1", "⌘2"])
        #expect(digits([.command, .shift]) == ["⇧⌘1", nil])
        #expect(digits([.command, .option]) == ["⌥⌘1", nil])
        #expect(digits([.command, .control]) == [nil, nil])
    }

    @Test("the lineups' numbers go while windows ride along")
    func strip() {
        func shows(_ state: DesktopsState) -> Bool {
            LineupStripView(
                state: state,
                pointer: DesktopsPointer(input: input(.command)),
                layer: JumpLayerKeys(),
                onShow: { _ in }
            ).showsNumber(1)
        }
        var state = DesktopsLineupStripTests.state()
        #expect(shows(state))
        state.select(
            window: WindowID(5),
            in: DesktopsPlace(screen: 1, line: 0)
        )
        #expect(state.press(.pickUp, repeated: false) == .moved)
        #expect(state.isCarrying)
        #expect(!shows(state))
    }

    @Test("the clipboard's rows take ⌘ and ⌥⌘ alone")
    func clipboard() {
        func press(_ held: Held, stale: Held = []) -> ClipboardPress? {
            ClipboardList.press(input(held, stale: stale))
        }
        #expect(press(.command) == ClipboardPress())
        #expect(press([.command, .option]) == ClipboardPress(plain: true))
        #expect(press([]) == nil)
        for other in [Held.shift, .control, [.shift, .option]] {
            #expect(press(other.union(.command)) == nil)
        }
        // The opener's ⌘ counts there, and its ⌥ does not (#4346).
        let opener: Held = [.option, .command]
        #expect(press(opener, stale: opener) == ClipboardPress())
    }
}
