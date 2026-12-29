import Foundation
import Testing

@testable import KiwiDesk

/// A click that moves focus from a control to the container around it
/// leaves no ring on the container (#4152). The decision is called
/// here and its inputs are read from source: real focus in a hosted
/// window depends on the Mac and on the other suites' windows, so
/// what SwiftUI reports is checked on the device.
@Suite("A click leaves no ring on a container", .tags(.census))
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
                    + "isHeld=nowguardSelf.refuses(focused:now,"
                    + "isClick:isClick)else{return}refuse()"
                    // A closing popover's hand-back is refused a turn
                    // later (#4427).
                    + "DispatchQueue.main.async{ifisHeld{refuse()}}}"
            )
        )
    }

    /// Focus a popover hands back lands long after the click (#4427).
    @Test("the pointer's last word refuses the container too")
    func readsTheSource() throws {
        #expect(
            try flat("Components/Common/ClickRingRefusal.swift").contains(
                "FocusSource.shared.refusesContainer"
                    + "||ClickBornFocus.isClickBorn("
            )
        )
        #expect(FocusSource.refuses(isPointer: true, voiceOver: false))
        // VoiceOver's cursor follows the focus.
        #expect(!FocusSource.refuses(isPointer: true, voiceOver: true))
        #expect(!FocusSource.refuses(isPointer: false, voiceOver: false))
    }

    /// A container the app focuses itself keeps its ring: each binding
    /// a refusal clears is set only right after a statement, in the
    /// refusal's file and the parts beside it.
    @Test("the app states the focus it gives a container")
    func statesItsFocus() throws {
        let sources = try SourceScan.censusSources(
            under: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Settings")
        )
        .map { file in
            (
                type: file.deletingPathExtension().lastPathComponent
                    .prefix { $0 != "+" },
                text: try SourceScan.strippedSource(at: file)
                    .filter { !$0.isWhitespace }
            )
        }
        var hosts = 0
        var statements = 0
        for host in sources {
            for match in host.text.matches(
                of: /ClickRingRefusal\{(\w+)=false\}/
            ) {
                hosts += 1
                let set = "\(match.1)=true"
                for part in sources where part.type == host.type {
                    let count = part.text.occurrences(of: set)
                    statements += count
                    #expect(
                        part.text.occurrences(
                            of: "FocusSource.shared.stated()" + set
                        ) == count,
                        "\(part.type) sets \(match.1) unstated"
                    )
                }
            }
        }
        #expect(hosts == 4)
        #expect(statements == 4)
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
                "SettingsSidebar.swift",
                ".background{ClickRingRefusal{listFocused=false}}"
                    + ".focusable().focused($listFocused)"
            ),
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
