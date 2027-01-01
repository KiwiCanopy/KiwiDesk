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
        reversed: Set<JumpAct> = []
    ) -> JumpFooter {
        var footer = JumpFooter(
            scope: scope,
            modifiers: held,
            opensNewWindow: true,
            stripSteps: true,
            lastAppCombo: KeyCombo.parse("option+tab")
        )
        footer.acts = JumpFooterActs(live: live, reversed: reversed)
        if scope == .spaces {
            let model = JumpModel(
                snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
                icons: [:],
                rowCap: 6
            )
            model.desktopsDoors.load = { DesktopsStateTests.overview() }
            model.setScope(.spaces)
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
        let tail = [
            "⌘Q Quit", "⌘H Hide", "⌘W Close", "⌘M Minimize", "⇥",
        ]
        let windows = texts(footer(.windows))
        #expect(windows.first == "↩ Jump")
        #expect(windows.contains("⌘1–9 Quick jump"))
        #expect(windows.contains("⌘↩ New window"))
        #expect(windows.contains("⇧") && windows.contains("⌥"))
        #expect(
            windows.suffix(5) == tail
        )
        // Next app and the side switch share the one ⇥.
        #expect(windows.filter { $0 == "⇥" }.count == 1)
        let desk = texts(footer(.spaces))
        #expect(desk.prefix(2) == ["↩ Jump", "⇧"])
        #expect(desk.suffix(5) == tail)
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
        let hidden = texts(footer(.windows, reversed: [.hide]))
        #expect(hidden.contains("⌘H Show"))
        #expect(hidden.contains("⌘M Minimize"))
        let minimized = texts(footer(.windows, reversed: [.minimize]))
        #expect(minimized.contains("⌘M Restore"))
    }

    @Test("⌘↩ goes, then the four fold to their keys, then go")
    func shedding() throws {
        LocalizationManager.shared.select("en")
        let line = try #require(
            footer(.windows, live: [.minimize]).commandLine
        )
        let steps = JumpFooter.commandSteps(line)
        #expect(steps.first == line)
        #expect(steps.last?.isEmpty == true)
        func acts(_ step: Int) -> [String] {
            steps[step].filter { $0.act != nil }.map(\.text)
        }
        #expect(!steps[1].map(\.text).contains("⌘↩ New window"))
        #expect(
            acts(1)
                == ["⌘Q Quit", "⌘H Hide", "⌘W Close", "⌘M Minimize"]
        )
        #expect(acts(2) == ["⌘Q Quit", "⌘H Hide", "⌘W Close", "⌘M"])
        // Folded it is a keycap, and lights as before.
        let folded = try #require(steps[2].first { $0.act == .minimize })
        #expect(folded.keycap && folded.lit)
        #expect(acts(3) == ["⌘Q Quit", "⌘H Hide", "⌘W", "⌘M"])
        #expect(acts(5) == ["⌘Q", "⌘H", "⌘W", "⌘M"])
        #expect(acts(6) == ["⌘Q", "⌘H", "⌘W"])
        #expect(acts(9).isEmpty)
        #expect(steps[9].first?.text == "↩ Jump")
        #expect(steps[9].last?.text == "⇥")
    }

    /// The Spaces side has no ⌘↩ to give up first.
    @Test("the words fit without ⌘↩, on Spaces with ⌘M as a key at most")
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
            for (scope, reversed) in [
                (JumpScope.windows, Set([JumpAct.hide])),
                (.windows, [.minimize]), (.spaces, []),
            ] {
                let footer = footer(scope, reversed: reversed)
                let line = try #require(footer.commandLine)
                let step = JumpFooter.commandSteps(line)[1]
                let width = NSHostingController(
                    rootView: footer.commandRow(step).font(.caption)
                ).sizeThatFits(in: CGSize(width: 4000, height: 400)).width
                #expect(width <= room, "\(code) \(scope): \(width)")
            }
        }
    }
}
