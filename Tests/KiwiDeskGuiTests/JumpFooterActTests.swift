import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The footer while ⌘ alone is held (#3951): ⌘Q, ⌘H and ⌘W join the
/// ⌘ hints, every other hint folds to its keycap, a hint lights only
/// where its key acts, and the line fits in every shipped language.
/// Main-actor spend: one hosting measurement per line per locale.
@Suite("KiwiHub footer under ⌘ (#3951)")
@MainActor
struct JumpFooterActTests {
    private func footer(
        _ scope: JumpScope,
        _ held: NSEvent.ModifierFlags = .command,
        live: Set<JumpAct> = Set(JumpAct.allCases),
        shows: Bool = false
    ) -> JumpFooter {
        var footer = JumpFooter(
            scope: scope,
            modifiers: held,
            opensNewWindow: true,
            stripSteps: true,
            lastAppCombo: KeyCombo.parse("option+tab")
        )
        footer.acts = JumpFooterActs(live: live, shows: shows)
        if scope == .desktops {
            let model = JumpModel(
                snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
                icons: [:],
                rowCap: 6
            )
            model.desktopsDoors.load = { DesktopsStateTests.overview() }
            model.setScope(.desktops)
            model.handle(.openSpace, repeated: false)
            footer.desktops = model.desktops.map {
                DesktopsFooterState($0.state)
            }
        }
        return footer
    }

    private func texts(_ footer: JumpFooter) -> [String] {
        (footer.commandLine ?? []).map(\.text)
    }

    @Test("the ⌘ line on Windows and inside a Space")
    func lines() {
        LocalizationManager.shared.select("en")
        let tail = ["⌘Q Quit", "⌘H Hide", "⌘W Close", "⇥"]
        let windows = texts(footer(.windows))
        #expect(windows.first == "↩ Jump")
        #expect(windows.contains("⌘1–9 Quick jump"))
        #expect(windows.contains("⌘↩ New window"))
        #expect(windows.contains("⇧") && windows.contains("⌥"))
        #expect(
            windows.suffix(4) == tail
        )
        // Next app and the side switch share the one ⇥.
        #expect(windows.filter { $0 == "⇥" }.count == 1)
        let desk = texts(footer(.desktops))
        #expect(desk.prefix(2) == ["↩ Jump", "⇧"])
        #expect(desk.suffix(4) == tail)
        #expect(desk.contains("⌘↑ Back"))
    }

    @Test("only ⌘ alone draws it, and a hint lights where it acts")
    func lighting() throws {
        LocalizationManager.shared.select("en")
        for held: NSEvent.ModifierFlags in [
            [], .shift, .option, [.shift, .command], [.option, .command],
        ] {
            #expect(footer(.windows, held).commandLine == nil, "\(held)")
        }
        #expect(footer(.view).commandLine == nil)
        var none = footer(.windows)
        none.acts = nil
        #expect(none.commandLine == nil)
        let line = try #require(
            footer(.windows, live: [.hide]).commandLine
        )
        #expect(line.filter(\.lit).compactMap(\.act) == [.hide])
        let hidden = texts(footer(.windows, shows: true))
        #expect(hidden.contains("⌘H Show"))
    }

    @Test("⌘↩, then the three shed where the line runs short")
    func shedding() throws {
        LocalizationManager.shared.select("en")
        let line = try #require(footer(.windows).commandLine)
        let one = JumpFooter.shedding(line, 1).map(\.text)
        #expect(!one.contains("⌘↩ New window"))
        #expect(one.contains("⌘W Close") && one.last == "⇥")
        let two = JumpFooter.shedding(line, 2).compactMap(\.act)
        #expect(two == [.quit, .hide])
        let four = JumpFooter.shedding(line, 4)
        #expect(four.compactMap(\.act).isEmpty)
        #expect(four.first?.text == "↩ Jump" && four.last?.text == "⇥")
        #expect(JumpFooter.shedding(line, line.count).isEmpty)
    }

    @Test("the whole ⌘ line fits in every shipped language")
    func fits() throws {
        defer { LocalizationManager.shared.select("en") }
        let directory = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/Resources/Locales")
        let codes = try FileManager.default.contentsOfDirectory(
            atPath: directory.path
        ).filter { $0.hasSuffix(".json") }.map { String($0.dropLast(5)) }
        #expect(codes.count > 1)
        typealias Row = JumpFooterRow<EmptyView, EmptyView>
        // Neither side draws a control beside the line while ⌘ acts.
        let room = JumpPanelView.width - 2 * Row.inset
        for code in codes {
            LocalizationManager.shared.select(code)
            for scope in [JumpScope.windows, .desktops] {
                let footer = footer(scope, shows: true)
                let line = try #require(footer.commandLine)
                let width = NSHostingController(
                    rootView: footer.commandRow(line).font(.caption)
                ).sizeThatFits(in: CGSize(width: 4000, height: 400)).width
                #expect(width <= room, "\(code) \(scope): \(width)")
            }
        }
    }
}
