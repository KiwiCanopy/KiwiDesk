import Foundation
import Testing

@testable import KiwiDeskCore

/// The keep document's `app_wide` root names each value by its
/// `gui.json` group and key (#1685): every stored member of
/// `AppWideSettings` reaches its group — one leaf, or one per field
/// for KiwiHub's keys (#2600) and two for its sides (#4166) — so a
/// member added without its group
/// reds the count.
@Suite("App-wide keep groups")
struct AppWideKeepGroupsTests {
    private func leaves(_ value: JSONValue) -> [[String]] {
        KeepPointer.diff(.object([:]), value)
    }

    /// Every member present, the ones absent by default included.
    private var full: AppWideSettings {
        var settings = AppWideSettings()
        // KiwiHub's keys are one member and a leaf per key (#2600),
        // each present only once set.
        for key in KiwiHubKey.allCases {
            settings.kiwiHubKeys[key] = "control+n"
        }
        // Its sides are one member and two leaves (#4166).
        settings.kiwiHubSides = KiwiHubSides(
            order: ["view"],
            enabled: ["view": false]
        )
        // KiwiVision's maximize is absent while off (#3064).
        settings.visionMaximize = .full
        return settings
    }

    @Test("every member is one leaf of its gui.json group")
    func everyMemberIsALeaf() {
        let settings = full
        // `animationPaceStored` is where the group is, not a value
        // (#3237), so it is no leaf.
        let members = Mirror(reflecting: settings).children
            .filter { $0.label != "animationPaceStored" }.count
        #expect(members > 0)
        #expect(
            leaves(settings.groupsJSON).count
                == members - 2 + KiwiHubKey.allCases.count + 2
        )
    }

    /// A keep writes a leaf through `patched` (#4461): one the config's
    /// decoder drops would be answered as kept and lost.
    @Test("every leaf is set, and removed, through patched")
    func everyLeafRoundTrips() throws {
        let document = full.groupsJSON
        let plain = AppWideSettings()
        for path in leaves(document) {
            let value = try #require(KeepPointer.value(at: path, in: document))
            let moved: JSONValue
            switch value {
            case .bool(let on): moved = .bool(!on)
            case .number(let number): moved = .number(number + 1)
            default: moved = value
            }
            let patched = try #require(plain.patched([path: moved]))
            #expect(
                KeepPointer.value(at: path, in: patched.groupsJSON) == moved,
                "\(path)"
            )
            // Nothing beside it moves.
            #expect(
                KeepPointer.diff(plain.groupsJSON, patched.groupsJSON)
                    .allSatisfy { $0 == path },
                "\(path)"
            )
        }
        var back: [[String]: JSONValue?] = [:]
        for path in KeepPointer.diff(document, plain.groupsJSON) {
            back.updateValue(
                KeepPointer.value(at: path, in: plain.groupsJSON),
                forKey: path
            )
        }
        #expect(!back.isEmpty)
        #expect(full.patched(back)?.groupsJSON == plain.groupsJSON)
    }

    @Test("a value the decoder refuses patches nothing")
    func badValueIsRefused() {
        let bad: [[String]: JSONValue?] = [
            ["refusal", "sound"]: .string("loud")
        ]
        #expect(AppWideSettings().patched(bad) == nil)
    }

    @Test("a member is named by its stored key")
    func storedKeys() {
        var settings = AppWideSettings()
        let before = settings.groupsJSON
        settings.refusalSound.toggle()
        #expect(
            KeepPointer.diff(before, settings.groupsJSON)
                == [["refusal", "sound"]]
        )
        // The scroll step's pick is its own leaf (#2971).
        var scroll = AppWideSettings()
        scroll.spaceScrollTransition = .none
        #expect(
            KeepPointer.diff(before, scroll.groupsJSON)
                == [["space", "scroll_transition"]]
        )
    }
}
