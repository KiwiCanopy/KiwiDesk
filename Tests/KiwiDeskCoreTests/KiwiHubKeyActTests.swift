import Foundation
import Testing

@testable import KiwiDeskCore

/// `kiwihub.set_key` and the keys KiwiHub took for quit and hide
/// (#3951): ⌘Q and ⌘H are refused, and a config load that sets one
/// is told why in Config Issues; an always-refused chord is not.
@Suite("KiwiHub keys and ⌘Q ⌘H (#3951)")
@MainActor
struct KiwiHubKeyActTests {
    @Test("⌘Q, ⌘H and ⌘M are refused and named in Config Issues")
    func refusedAndNamed() {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwihub-act-\(UUID().uuidString)")
        )
        core.typoIssues = []
        for combo in ["cmd+q", "cmd+h", "cmd+m", "ctrl+return", "cmd+w"] {
            _ = core.execute(
                "kiwihub.set_key",
                args: [.string("left"), .string(combo)]
            )
        }
        #expect(core.appWide.kiwiHubKeys.left == nil)
        #expect(
            core.typoIssues?.map(\.kind) == [
                .kiwiHubKeyTaken(chord: "command+q", key: "left"),
                .kiwiHubKeyTaken(chord: "command+h", key: "left"),
                .kiwiHubKeyTaken(chord: "command+m", key: "left"),
            ]
        )
        // KiwiHub does nothing with a further modifier.
        #expect(
            core.execute(
                "kiwihub.set_key",
                args: [.string("left"), .string("ctrl+cmd+q")]
            ).isSuccess
        )
        #expect(core.typoIssues?.count == 3)
        // Outside a load nothing is recorded.
        core.typoIssues = nil
        #expect(
            !core.execute(
                "kiwihub.set_key",
                args: [.string("left"), .string("cmd+q")]
            ).isSuccess
        )
        #expect(core.typoIssues == nil)
    }

    @Test("⌘D and ⌘⌫ are refused, whether the history is on or off")
    func clipboardKeys() {
        let core = makeTestCore()
        func set(_ combo: String) -> Bool {
            core.execute(
                "kiwihub.set_key",
                args: [.string("left"), .string(combo)]
            ).isSuccess
        }
        #expect(!set("cmd+d"))
        #expect(!set("cmd+delete"))
        #expect(set("alt+cmd+d"))
        #expect(set("ctrl+d"))
        core.setAppWide(persisting: false) {
            $0.kiwiHubKeys.down = "command+d"
        }
        #expect(core.appWide.kiwiHubKeys.taken.map(\.key) == [.down])
    }

    @Test("a key gui.json still holds is named too")
    func storedKey() {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwihub-act-\(UUID().uuidString)")
        )
        core.setAppWide(persisting: false) {
            $0.kiwiHubKeys.down = "command+h"
            $0.kiwiHubKeys.up = "control+p"
        }
        core.refreshConfigIssues()
        #expect(
            core.configIssues.filter { $0.source == "gui.json" }
                .map(\.kind) == [
                    .kiwiHubKeyTaken(chord: "command+h", key: "down")
                ]
        )
    }
}
