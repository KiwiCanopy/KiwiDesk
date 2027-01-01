import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The footer while letting go picks (#3964): the first hint names
/// the shortcut's own keys, Hyper's press and back chord read as the
/// panel reads them, and the line fits in every shipped language.
/// Main-actor spend: one hosting measurement per line per locale.
@Suite("KiwiHub footer on let-go (#3964)")
@MainActor
struct JumpFooterReleaseTests {
    private func footer(
        _ combo: String,
        _ held: NSEvent.ModifierFlags = []
    ) -> JumpFooter {
        let opener = KeyCombo.parse(combo)
        var footer = JumpFooter(
            scope: .windows,
            heldNow: held,
            opensNewWindow: true,
            stripSteps: true,
            lastAppCombo: opener
        )
        footer.release = JumpRelease(opener)
        footer.layer.hyperHeld = footer.release?.hyper == true
        return footer
    }

    @Test("the first hint names the shortcut's modifiers")
    func words() {
        LocalizationManager.shared.select("en")
        #expect(footer("option+tab").hints[0] == "Let go of ⌥ to switch")
        #expect(
            footer("ctrl+option+cmd+tab").hints[0]
                == "Let go of ⌃⌥⌘ to switch"
        )
        #expect(footer("hyper+tab").hints[0] == "Let go of ✦ to switch")
        #expect(footer("option+tab").lit.contains(0))
        var app = footer("option+tab")
        app.selectionOpens = true
        #expect(app.hints[0] == "Let go of ⌥ to switch")
        app.release = nil
        #expect(app.hints[0] == "↩ Open")
        var command = footer("cmd+tab", .command)
        command.acts = JumpFooterActs()
        #expect(
            command.commandLine?.first?.text == "Let go of ⌘ to switch"
        )
    }

    @Test("under Hyper ⇥ is the opener's and ⇧⇥ its back chord")
    func hyperChords() {
        LocalizationManager.shared.select("en")
        let held = footer("hyper+tab")
        #expect(held.openerLit([]) && held.tabStep([]) == nil)
        #expect(held.openerHint([]) == "✦⇥ Next app")
        #expect(held.openerHint(.shift) == "✦⇧⇥ Previous app")
        // Once KiwiHub stays open Hyper's keys still answer (#3964).
        var stays = held
        stays.release = nil
        #expect(stays.openerLit([]) && stays.tabStep([]) == nil)
        var up = stays
        up.layer.hyperHeld = false
        #expect(!up.openerLit([]) && up.tabStep([]) == true)
        #expect(up.openerHint(.shift) == "✦⇥ Next app")
        // Another key of Hyper's leaves ⇥ to the sides.
        #expect(footer("hyper+j").tabStep([]) == true)
        var other = footer("option+tab")
        other.layer.hyperHeld = true
        #expect(other.tabStep([]) == true)
    }

    @Test("a Hyper opener's back chord is read while Hyper is held")
    func hyperBack() {
        let opener = KeyCombo.parse("hyper+tab")
        #expect(JumpKey.back(of: opener) == nil)
        let back = JumpKey.back(of: opener, hyperHeld: true)
        #expect(
            JumpKey.of(
                keyCode: JumpKey.tab,
                modifiers: .shift,
                naming: false,
                back: back
            ) == .side(-1)
        )
        // Let go, ⇧J types a capital J.
        #expect(JumpKey.back(of: KeyCombo.parse("hyper+j")) == nil)
    }

    /// ⌘⇥ holds ⌘ from the start, so it is the ⌘ line that shows; the
    /// let-go hint is its long one.
    @Test("⌘Q and ⌘H keep their words, ⌘W and ⌘M their keys at least")
    func commandLineFits() throws {
        defer { LocalizationManager.shared.select("en") }
        typealias Row = JumpFooterRow<EmptyView, EmptyView>
        let room = JumpPanelView.width - 2 * Row.inset
        let codes = try JumpFooterKeycapTests.locales()
        #expect(codes.count > 1)
        for code in codes {
            LocalizationManager.shared.select(code)
            var footer = footer("cmd+tab", .command)
            for reversed in [Set<JumpAct>(), [.hide], [.minimize]] {
                footer.acts = JumpFooterActs(live: [], reversed: reversed)
                let line = try #require(footer.commandLine)
                // ⌘↩ gone, ⌘M and ⌘W folded.
                let step = JumpFooter.commandSteps(line)[3]
                #expect(step.count { $0.act != nil } == JumpAct.allCases.count)
                let width = NSHostingController(
                    rootView: footer.commandRow(step).font(.caption)
                ).sizeThatFits(in: CGSize(width: 4000, height: 400)).width
                #expect(width <= room, "\(code): \(width) of \(room)")
            }
        }
    }

    /// Short of room the line sheds; the let-go hint never does.
    @Test("the let-go hint is worded in every language")
    func restLineKeepsIt() throws {
        defer { LocalizationManager.shared.select("en") }
        for code in try JumpFooterKeycapTests.locales() {
            LocalizationManager.shared.select(code)
            let footer = footer("ctrl+option+cmd+tab")
            let levels = JumpFooter.collapseOrder.count
            let drawn = footer.windowsDrawn(held: [], level: levels, shown: 2)
            #expect(drawn.first == footer.pickHint, "\(code)")
            #expect(footer.pickHint.contains("⌃⌥⌘"), "\(code)")
        }
    }
}
