import Foundation
import Testing

/// The live mouse-button read stays behind its seam
/// (#1103/#1199) — the same defect class as tests seizing the
/// real global hotkey chords (#565), one step removed: no
/// initializer touches the OS here, the touch is a production
/// DEFAULT reading live host state on every decision.
///
/// Three Core sites consulted `NSEvent.pressedMouseButtons`
/// directly — the mouse-follows-focus gate, `isResizeGesture`
/// and the drag pipeline's press check — so a developer using
/// their Mac while `swift test` ran changed the verdict of
/// whichever test happened to be running. They now read
/// `MouseTracker.pressedButtons`, which `makeTestCore` pins;
/// `.claude/rules/tests-machine.md` carries the measurements.
///
/// A sibling of `MachineTouchTests` rather than a needle inside
/// it: that file is at the §2.1 ceiling, and this is the same
/// split `StatusItemSeamGuardTests` already carries. It is also
/// the one register of who may read that mask — the Settings
/// census in `ArrivalRingTests` routes focusable controls
/// through `ClickBornFocus` and defers the home question here.
///
/// Stated residue, both of it. The needle is ONE spelling of the
/// host read: a second reading of the same fact through another
/// API (`CGEventSource.buttonState`) is invisible to it — widen
/// the matcher before excusing a site that takes one. And a
/// census answers WHERE the read lives, never what reads it, so
/// a `pressedButtons` default gutted to a constant beside a read
/// left elsewhere in the file passes; no behavioural test can
/// close that, since the live default answers whatever the host
/// does (guard-prover, 2026-09-06).
@Suite("The live mouse-button read stays behind its seam", .tags(.census))
struct MouseButtonSeamGuardTests {
    private static let root = SourceScan.repoRoot(
        from: #filePath
    )
    private static let productionTrees = [
        root.appendingPathComponent("Sources/KiwiDeskCore"),
        root.appendingPathComponent("Sources/KiwiDesk"),
    ]

    /// The homes: Core's injected seam, the GUI's click-born-focus
    /// reading, which `ArrivalRingTests` separately holds every
    /// focusable Settings control to, and KiwiHub's, telling a click
    /// elsewhere from an app its ⌘Q sent away (#3951), which only a
    /// panel on screen asks and no suite shows one.
    private static let allowed = [
        "ClickBornFocus.swift",
        "JumpPanelController+Act.swift",
        "MouseTracker.swift",
    ]

    /// The pointer read's homes (#1532, the same class one read
    /// over): the drag pipeline's cursor seam (#1103), the
    /// reveal-strip seam beside `pressedButtons`, the GUI's
    /// shortcuts and Jump to window panels placing themselves
    /// under the pointer at open — a one-shot position no suite
    /// measures — and the hover peek's hull hold, pinned by both
    /// `makeTestCore` twins (#1946).
    private static let pointerHomes = [
        // The layout picker's pointer (#762).
        "BarContextMenus.swift",
        "BarPeek.swift",
        "KiwiCore+Drag.swift",
        "MouseTracker.swift",
        // The shortcuts and Jump to window panels open on the
        // screen under the pointer (#1875).
        "PanelHandBack.swift",
        // The key panel's selection follows a real pointer move
        // (#2229); its suites pin `currentPointer`.
        "JumpModel.swift",
        // The pointer rest's location at a rest (#1869), read
        // only after a monitor both twins pin inert delivered a move
        // or a press.
        "PointerRest.swift",
        // A searchable dropdown's cursor moves on a real pointer
        // move (owner ruling 2026-10-17); `DropdownCursorTests`
        // hands the model its pointer.
        "DropdownCursor.swift",
        // A hiding shelf's band and retract read the pointer
        // (#761); both twins pin its monitor inert and its
        // location off every screen.
        "ShelfRevealer.swift",
        // The update popup closes on a press outside it (#4305);
        // the read sits inside the `addOutsideMonitors` seam, which
        // its suites replace.
        "UpdatePopupPanel.swift",
    ]

    @Test("the live pointer read stays in its seam homes")
    func pointerReadHomes() throws {
        let sites = try Self.productionTrees.flatMap {
            try SourceScan.identifierSites(
                of: "NSEvent.mouseLocation",
                under: $0
            )
        }
        for home in Self.pointerHomes {
            let reads = sites.filter {
                $0.file.lastPathComponent == home
            }
            #expect(
                reads.count == 1,
                "\(home) reads the pointer \(reads.count) times"
            )
        }
        let strays = sites.filter {
            !Self.pointerHomes.contains($0.file.lastPathComponent)
        }
        let listed = strays.map(\.site).joined(separator: ", ")
        #expect(
            strays.isEmpty,
            "live pointer read outside a seam: \(listed)"
        )
    }

    /// The CoreGraphics pointer read, a third API for the same fact:
    /// the warp's own cursor check (#186) and the screen handoff's
    /// pointer screen (#2548), both inert in every test core.
    private static let eventPointerHomes = [
        "KiwiCore+BootSeams.swift",
        "MouseTracker.swift",
    ]

    @Test("the CoreGraphics pointer read stays in its seam homes")
    func eventPointerReadHomes() throws {
        let sites = try Self.productionTrees.flatMap {
            try SourceScan.identifierSites(
                of: "CGEvent(source: nil)",
                under: $0
            )
        }
        for home in Self.eventPointerHomes {
            let reads = sites.filter {
                $0.file.lastPathComponent == home
            }
            #expect(
                reads.count == 1,
                "\(home) reads the pointer \(reads.count) times"
            )
        }
        let strays = sites.filter {
            !Self.eventPointerHomes.contains($0.file.lastPathComponent)
        }
        let listed = strays.map(\.site).joined(separator: ", ")
        #expect(
            strays.isEmpty,
            "live pointer read outside a seam: \(listed)"
        )
    }

    /// The window-relative pointer read (#1665), a second API for
    /// the fact `NSEvent.mouseLocation` names, so the census above
    /// cannot see it: the bar hover seam, and the Settings caption
    /// asking whether a link sits under the pointer at a redraw.
    private static let windowPointerHomes = [
        "BarHoverHit.swift",
        "CaptionTextView.swift",
    ]

    @Test("the window pointer read stays in its seam homes")
    func windowPointerReadHomes() throws {
        let sites = try Self.productionTrees.flatMap {
            try SourceScan.identifierSites(
                of: "mouseLocationOutsideOfEventStream",
                under: $0
            )
        }
        for home in Self.windowPointerHomes {
            let reads = sites.filter {
                $0.file.lastPathComponent == home
            }
            #expect(
                reads.count == 1,
                "\(home) reads the pointer \(reads.count) times"
            )
        }
        let strays = sites.filter {
            !Self.windowPointerHomes.contains($0.file.lastPathComponent)
        }
        let listed = strays.map(\.site).joined(separator: ", ")
        #expect(
            strays.isEmpty,
            "live window pointer read outside a seam: \(listed)"
        )
    }

    @Test("the button mask is read in exactly its homes")
    func buttonsReadOnlyBehindTheSeam() throws {
        let sites = try Self.productionTrees.flatMap {
            try SourceScan.identifierSites(
                of: "NSEvent.pressedMouseButtons",
                under: $0
            )
        }
        // Counted PER FILE, not as a total: a total stays green
        // when a read migrates from one allowed home into the
        // other. One each — zero means the scan looks at the
        // wrong tree or the needle rotted, and a SECOND read
        // grown *inside* an allowed file is exactly what the
        // stray filter below cannot see.
        for home in Self.allowed {
            let reads = sites.filter {
                $0.file.lastPathComponent == home
            }
            #expect(
                reads.count == 1,
                "\(home) reads the mask \(reads.count) times"
            )
        }
        let strays = sites.filter {
            !Self.allowed.contains($0.file.lastPathComponent)
        }
        let listed = strays.map(\.site).joined(separator: ", ")
        #expect(
            strays.isEmpty,
            "live mouse-button read outside the seam: \(listed)"
        )
    }

    /// The live host reads `wireDrag` and the seam defaults
    /// leave on every core a suite builds — the button mask, the
    /// cursor, since #1532 the reveal-strip read, since #2224 the
    /// revealed app's open-menu read, since #2548 the pointer's
    /// screen, and since #3200 macOS's Natural scrolling. Deleting
    /// a pin from BOTH twins is otherwise silent: the
    /// twins-identical scan sees only a one-sided deletion, and a
    /// behavioural read answers 0 on a quiet host either way —
    /// which is exactly the run where the defect is invisible. The
    /// `DesktopCensusSeamTests` shape, one subsystem over.
    ///
    /// Residue, same class as the read census above: the needles
    /// are one spelling each, so a pin re-written equivalently
    /// (`{ CGPoint.zero }`) reads as missing. Fail-closed, and
    /// the message names the target it is missing from.
    @Test("makeTestCore pins every live mouse read")
    func testCorePinsEveryMouseRead() throws {
        let twins = ["KiwiDeskCoreTests", "KiwiDeskGuiTests"]
            .map {
                Self.root.appendingPathComponent(
                    "Tests/\($0)/TestCore.swift"
                )
            }
        for twin in twins {
            let source = try SourceScan.strippedSource(at: twin)
            // Both twins ARE `TestCore.swift`, so the message
            // names the target directory instead.
            let target = twin.deletingLastPathComponent()
                .lastPathComponent
            #expect(
                source.contains(
                    "mouse.pressedButtons = { 0 }"
                )
                    && source.contains(
                        "drag.cursorLocation = { .zero }"
                    )
                    && source.contains(
                        "mouse.pointerInMenuBarStrip = { false }"
                    )
                    && source.contains(
                        "mouse.menuOpen = { _ in false }"
                    )
                    && source.contains(
                        "mouse.pointerDisplay = { nil }"
                    )
                    && source.contains(
                        "BarHoverHit.pointerOverride = { _ in"
                            + " BarHoverHit.offWindow }"
                    )
                    && source.contains(
                        "shelves.reveal.makeMonitor = { _ in nil }"
                    )
                    && source.contains(
                        "shelves.reveal.location = {"
                    )
                    // macOS's own auto-hidden edges (#3349).
                    && source.contains(
                        "shelves.reveal.macEdges = { .none }"
                    )
                    // macOS's Natural scrolling (#3200).
                    && source.contains(
                        "mouse.scroll.host = .unset"
                    ),
                .init(rawValue: "\(target) misses a pin")
            )
        }
    }
}
