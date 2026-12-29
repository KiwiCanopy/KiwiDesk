import Foundation
import Testing

/// The SHELL's own focus statement — the exemplar gui.md cites
/// for "every shape change states a focus destination", which had
/// no needle at all until #998: a navigation focuses the content
/// pane. Since #4152 no page is left for a navigator to return
/// to, so the Home card's return restore retired with Home.
///
/// Split from `KeyboardActionParityTests.swift` under the §2.1
/// ceiling, same suite. Per-file private helpers are the
/// convention, so the small wiring/squash pair below is a
/// deliberate copy of that file's.
///
/// The raise needle spans the WHOLE `onChange` closure,
/// including its key: #998 shipped as a wiring keyed on
/// `destination != nil`, which fired on one navigation shape
/// and never on page→page — so the raise existed, read as
/// correct, and stated no destination on one navigation path.
///
/// The raise needle carries its NEIGHBOUR — the shell's
/// `.ignoresSafeArea` — for the same reason it carries its key:
/// naming the file alone says the closure is somewhere in
/// `SettingsView.swift`, and `guard-prover` (2026-09-01) showed
/// the cost of a raise moved onto a branch the navigation tears
/// down. Reordering that chain reds this on purpose: read the
/// message, do not chase the bytes.
///
/// The raise lives on `structuredShell` rather than on the pane
/// it focuses (#996): `onChange` does not fire on a view's first
/// appearance, so a closure hung on a pane the navigation
/// CREATES states nothing on exactly that navigation.
extension KeyboardActionParityTests {
    @Test("the shell states its focus destination")
    func shellStatesItsFocusDestinations() throws {
        let wirings: [ShellWiring] = [
            ShellWiring(
                "SettingsView+Detail.swift",
                ".focusable() .focused($contentFocused)",
                "the content pane is the push destination (#996) "
                    + "— and BOTH halves: an unattached "
                    + "@FocusState moves focus nowhere, and a "
                    + "container that never took `.focusable()` "
                    + "cannot be assigned to in the first place, "
                    + "which is the half a Button gave free"
            ),
            ShellWiring(
                "SettingsView.swift",
                ".ignoresSafeArea(.container, edges: .top) "
                    + ".onChange(of: model.destination) { _, _ in "
                    + "if model.nav.navigationMovesFocus "
                    + "{ FocusSource.shared.stated() "
                    + "contentFocused = true } }",
                "and the raise is keyed on the VALUE, on the "
                    + "shell's own chain: keyed on a presence it "
                    + "fires on one navigation shape only, so a "
                    + "page→page navigation destroys the focused "
                    + "subtree and states nothing (#998) — and it "
                    + "is GATED on the input source, or a mouse "
                    + "click draws a focus ring macOS would not "
                    + "have drawn (#991)"
            ),
            ShellWiring(
                "SettingsModel.swift",
                "didSet { nav.navigationMovesFocus = "
                    + "SettingsInputSource.movesFocus",
                "and the input source is recorded where every "
                    + "navigation path already passes — the "
                    + "destination write itself — so a path added "
                    + "later cannot forget it, and the read "
                    + "happens while macOS is still dispatching "
                    + "the event that caused the navigation "
                    + "(#991)"
            ),
        ]
        let dir = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
        let files = try SourceScan.censusSources(under: dir)
        for wiring in wirings {
            let file = try #require(
                files.first {
                    $0.lastPathComponent == wiring.file
                },
                "\(wiring.file) is gone"
            )
            let source = squashedShell(
                SourceScan.stripComments(
                    try String(contentsOf: file, encoding: .utf8)
                )
            )
            #expect(
                source.contains(squashedShell(wiring.needle)),
                Comment(
                    rawValue:
                        "\(wiring.file) lost `\(wiring.needle)` "
                        + "— \(wiring.why), and the failure is "
                        + "silent to everything except a person "
                        + "using the keyboard"
                )
            )
        }
    }
}

extension KeyboardActionParityTests {
    /// WHERE the raise hangs, read as DEPTH rather than as
    /// adjacency.
    ///
    /// The neighbour in the needle above pins the pair's order,
    /// which catches the raise moving on its own. It does not
    /// catch the pair moving TOGETHER into a branch — adjacency
    /// survives that, and the raise is then hung on the subtree
    /// the navigation tears down, which is #996/#998's defect
    /// exactly (`guard-prover`, 2026-09-01). What tells the two
    /// placements apart is nesting: the raise must sit on the
    /// chain that OUTLIVES both branches, never inside the
    /// closure that builds them.
    @Test("the raise hangs outside the branch it focuses")
    func raiseHangsOnTheOuterChain() throws {
        let dir = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
        let files = try SourceScan.censusSources(under: dir)
        let file = try #require(
            files.first {
                $0.lastPathComponent == "SettingsView.swift"
            },
            "SettingsView.swift is gone"
        )
        let source = SourceScan.stripComments(
            try String(contentsOf: file, encoding: .utf8)
        )
        let shell = try #require(
            SourceScan.declarationBody(
                after: "private func structuredShell(",
                in: source
            ),
            Comment(
                rawValue:
                    "`structuredShell` is gone — the shell that "
                    + "outlives both branches is where the raise "
                    + "belongs"
            )
        )
        let raise = squashedShell(".onChange(of: model.destination)")
        #expect(
            squashedShell(shell).contains(raise),
            "the arrival raise left structuredShell entirely"
        )
        // Any deeper brace is a closure or a branch the switch swaps:
        // the sidebar, the title blocks, the pages (#4152 ▸ Ruling 7).
        #expect(
            try depth(of: ".onChange(of: model.destination)", in: shell)
                == depth(of: "return ZStack(", in: shell),
            Comment(
                rawValue:
                    "the arrival raise is INSIDE a closure of "
                    + "structuredShell — hung on a branch the switch "
                    + "swaps, it fires from the subtree being torn "
                    + "down and states nothing. It belongs on the "
                    + "shell's own chain, which outlives them (#996)"
            )
        )
    }

    /// How many braces are open where `needle` first stands.
    private func depth(
        of needle: String,
        in source: String
    ) throws -> Int {
        let at = try #require(
            source.range(of: needle),
            "`\(needle)` is gone"
        )
        return source[..<at.lowerBound].reduce(0) { open, character in
            switch character {
            case "{": open + 1
            case "}": open - 1
            default: open
            }
        }
    }
}

/// Whitespace-free source, so a needle survives the formatter
/// wrapping a call across lines — this file's copy of the main
/// file's private `squashed` (per-file helpers, tests.md).
private func squashedShell(_ source: String) -> String {
    source.split(whereSeparator: \.isWhitespace).joined()
}

/// One focus wiring: file, use-site needle, and why it matters.
private struct ShellWiring {
    let file: String
    let needle: String
    let why: String

    init(_ file: String, _ needle: String, _ why: String) {
        self.file = file
        self.needle = needle
        self.why = why
    }
}
