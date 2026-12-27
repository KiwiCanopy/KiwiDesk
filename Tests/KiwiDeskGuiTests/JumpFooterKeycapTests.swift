import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The Windows footer collapses its modifier hints to keycaps
/// before it sheds any (#3249 ▸ Ruling 3): the set is picked once
/// per language on its widest held state, and the hint the held
/// chord lights is always worded.
@Suite("KiwiHub footer keycaps (#3249)")
@MainActor
struct JumpFooterKeycapTests {
    static func locales() throws -> [String] {
        let directory = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDeskCore/Resources/Locales"
            )
        return try FileManager.default.contentsOfDirectory(
            atPath: directory.path
        )
        .filter { $0.hasSuffix(".json") }
        .map { String($0.dropLast(5)) }
        .sorted()
    }

    private func width(_ view: some View) -> CGFloat {
        NSHostingController(
            rootView: view.font(.caption)
                .fixedSize(horizontal: true, vertical: true)
        )
        .sizeThatFits(in: CGSize(width: 4000, height: 400)).width
    }

    /// The Windows footer's room: the panel less the row's inset,
    /// with no controls beside it.
    private var room: CGFloat {
        typealias Row = JumpFooterRow<EmptyView, EmptyView>
        return JumpPanelView.width - 2 * Row.inset
    }

    /// Which modifier hints each language draws as keycaps, at its
    /// widest: the strip stepping and the last-app opener bound
    /// (#3249 ▸ Ruling 6). A catalog edit that moves a language
    /// into or out of keycaps reds here, and is a ruling: fr and
    /// pt-BR took two once ⇧⇥ and Previous app joined (#3667).
    @Test("each language's keycaps are pinned")
    func windowsKeycapsArePinned() throws {
        defer { LocalizationManager.shared.select("en") }
        // How many `collapseOrder` levels each draws as keycaps;
        // nil where even all three leave a held state too wide, so
        // the line sheds from the end.
        // ⌘↩ New window folds into the digits' ⌘ keycap (#3769),
        // never a bare ⌘↩ of its own, so English draws ⌥ and ⌘.
        let pinned: [String: Int?] = [
            "de": 3, "en": 2, "es": 2, "fr": 2, "it": 2, "ja": 2,
            "ko": 0, "pt-BR": 2, "ru": nil, "zh-Hans": 0,
            "zh-Hant": 0,
        ]
        let codes = try Self.locales()
        #expect(Set(codes) == Set(pinned.keys), "a catalog is unpinned")
        let levels = 0...JumpFooter.collapseOrder.count
        for code in codes {
            LocalizationManager.shared.select(code)
            let footer = JumpFooter(
                scope: .windows,
                stripSteps: true,
                lastAppCombo: KeyCombo.parse("option+tab")
            )
            let level = levels.first { level in
                JumpFooter.fittingStates.allSatisfy {
                    let held = NSEvent.ModifierFlags(rawValue: $0.latched)
                    let row = footer.holding($0)
                        .windowsRow(held: held, level: level)
                    return width(row) <= room
                }
            }
            print("footer keycaps \(code): \(level.map(String.init) ?? "-")")
            #expect(level == pinned[code] ?? nil, "\(code)")
        }
    }

    /// The hint a held chord lights is the one it keeps worded, so
    /// the lit hint is never a bare key.
    @Test("the lit hint is the worded one under every chord")
    func litIsWorded() {
        LocalizationManager.shared.select("en")
        // The hint each chord lights, stated apart from the code:
        // ⌘ the digits, else ⌥ Swap here, else ⇧ Move here.
        let expected: [(NSEvent.ModifierFlags, Int)] = [
            ([], 0), (.shift, 1), (.option, 2), ([.shift, .option], 2),
            (.command, 3), ([.shift, .command], 3),
            ([.option, .command], 3), ([.shift, .option, .command], 3),
        ]
        for (held, lit) in expected {
            let footer = JumpFooter(scope: .windows, modifiers: held)
            #expect(footer.windowsLeading == lit, "\(held)")
            let full = footer.windowsSlots(held: held)[lit].text
            for level in 0...JumpFooter.collapseOrder.count {
                let drawn = footer.windowsDrawn(held: held, level: level)
                #expect(drawn[lit] == full, "\(held) at \(level)")
            }
        }
        // A pick the selection refuses lights nothing (#2885).
        #expect(
            JumpFooter(
                scope: .windows,
                modifiers: .shift,
                selectionMoves: false
            ).windowsLeading == nil
        )
        #expect(
            JumpFooter(
                scope: .windows,
                modifiers: .option,
                selectionSwaps: false
            ).windowsLeading == nil
        )
        let rest = JumpFooter(scope: .windows).windowsSlots(held: [])
        #expect(rest.allSatisfy { !$0.held })
        #expect(rest[0].keycap == nil)
    }

    /// The same over every pair of keys the panel can draw: the
    /// opener's ⌘ lights the digits too (#4353).
    @Test("no lit hint draws as a bare key, the opener's keys held")
    func litIsWordedUnderTheOpener() {
        LocalizationManager.shared.select("en")
        let footer = JumpFooter(
            scope: .windows,
            opensNewWindow: true,
            lastAppCombo: KeyCombo.parse("option+tab")
        )
        var throughOpener = 0
        for state in JumpFooter.fittingStates {
            let held = NSEvent.ModifierFlags(rawValue: state.latched)
            let line = footer.holding(state)
            let all = line.windowsSlots(held: held)
            let lit = line.lit
            if line.openerDigits != nil { throughOpener += 1 }
            for level in 0...JumpFooter.collapseOrder.count {
                for slot in line.windowsDrawnSlots(held: held, level: level)
                where lit.contains(slot.index) {
                    #expect(
                        slot.text == all[slot.index].text,
                        "\(state) at \(level)"
                    )
                }
            }
        }
        #expect(throughOpener > 0)
    }

    /// The Windows line picks its keycaps on its widest held state,
    /// then sheds; a source scan, since a `ViewThatFits` candidate
    /// leaves no trace a headless test can read.
    @Test("the Windows line collapses on its widest state, then sheds")
    func windowsShapeIsWired() throws {
        func read(_ name: String) throws -> String {
            try SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent("Sources/KiwiDesk/Jump")
                    .appendingPathComponent(name)
            )
            .split(whereSeparator: \.isWhitespace).joined()
        }
        let text =
            try read("JumpFooter+Windows.swift")
            + read("JumpFooter+WindowsDrawn.swift")
        for needle in [
            // Every collapse level, then the shedding line, then
            // the truncating fallback, in one list of steps (#3271).
            "(0...levels).map(collapsed)+(0...count).reversed().map(shed)",
            "ViewThatFits(in:.horizontal){ForEach(WindowsFit.steps(",
            "case.collapsed(letlevel):windowsStable(level)",
            "windowsRow(held:modifiers,level:levels,shown:shown,"
                + "lit:lit)}}row([],fixed:false)",
            "ForEach(fittingWindows(level),id:\\.self){stateinholding(state)"
                + ".windowsRow(held:NSEvent.ModifierFlags(rawValue:"
                + "state.latched),level:level).hidden()}",
            "windowsRow(held:modifiers,level:level,lit:lit)",
            "collapsed.contains(index)&&!all[index].held",
            // The row draws what `windowsDrawn` decided.
            "ForEach(Array(drawn.enumerated()),id:\\.offset)",
            "ifslot.text==all[slot.index].keycap{JumpKeycap(glyph:slot.text)"
                + ".foregroundStyle(ink)",
            "reduceMotion?nil:.easeOut(", "value:drawn",
        ] {
            #expect(text.occurrences(of: needle) == 1, "\(needle)")
        }
        let chrome = try read("JumpPanelChrome.swift")
        #expect(chrome.contains("}elseifscope==.windows{windowsFitted"))
    }
}
