import Foundation
import Testing

@testable import KiwiDesk

/// A click that moves focus from a control to the container around it
/// leaves no ring on the container (#4152). The decision is called
/// here and its inputs are read from source: real focus in a hosted
/// window depends on the Mac and on the other suites' windows, so
/// what SwiftUI reports is checked on the device.
@Suite("A click leaves no ring on a container")
@MainActor
struct ClickRingRefusalTests {
    @Test("only a click on the container itself is refused")
    func onlyOwnClicks() {
        #expect(ClickRingRefusal.refuses(focused: true) { true })
        // Tab onto the container keeps its ring.
        #expect(!ClickRingRefusal.refuses(focused: true) { false })
        // A click into a field inside keeps its caret (#1279, #1309).
        #expect(!ClickRingRefusal.refuses(focused: false) { true })
        #expect(!ClickRingRefusal.refuses(focused: false) { false })
    }

    /// `isFocused` answers for the container alone; a container's own
    /// binding is true with focus on something inside it too.
    @Test("the refusal reads the container's own focus")
    func readsOwnFocus() throws {
        let source = try flat("Components/Common/ClickRingRefusal.swift")
        #expect(
            source.contains(
                "@Environment(\\.isFocused)privatevarisFocused"
            )
        )
        #expect(
            source.contains(
                ".onChange(of:isFocused,initial:true){_,nowin"
                    + "ifSelf.refuses(focused:now,isClick:isClick)"
                    + "{refuse()}}"
            )
        )
    }

    private func flat(_ file: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Settings/")
                .appendingPathComponent(file)
        )
        .filter { !$0.isWhitespace }
    }

    @Test("every container hosts it inside its focus")
    func wiring() throws {
        for (file, chain) in [
            (
                "SettingsView+Detail.swift",
                // Above the focus shape, which it must not widen.
                ".background{ClickRingRefusal{contentFocused=false}}"
                    + ".contentShape(.focusEffect,"
            ),
            (
                "Components/Screens/SpaceAssignmentChip.swift",
                ".background{ClickRingRefusal{focused=false}}"
                    + ".focusable().focused($focused)"
            ),
            (
                "Components/Screens/ScreenAreaPane.swift",
                ".background{ClickRingRefusal{focused=false}}"
                    + ".focusable().focused($focused)"
            ),
        ] {
            let source = try flat(file)
            #expect(source.contains(chain), "\(file)")
        }
    }
}
