import Foundation
import Testing

@testable import KiwiDeskCore

/// The keep document's `app_wide` root names each value by its
/// `gui.json` group and key (#1685): every stored member of
/// `AppWideSettings` reaches its group — one leaf, or one per field
/// for KiwiHub's keys (#2600) and sides (#4166) — so a
/// member added without its group
/// reds the count.
@Suite("App-wide keep groups")
struct AppWideKeepGroupsTests {
    private func leaves(_ value: JSONValue) -> [[String]] {
        KeepPointer.diff(.object([:]), value)
    }

    /// A rule's key is the user's own, so no list of every leaf can
    /// name it (#4526).
    private static let windowRule = "com.x:Video"
    private static let windowRulePath = [
        "kiwihub", "window_rule", windowRule,
    ]

    /// Every member present, the ones absent by default included.
    private var full: AppWideSettings {
        var settings = AppWideSettings()
        for key in KiwiHubKey.allCases {
            settings.kiwiHubKeys[key] = "control+n"
        }
        settings.kiwiHubSides = KiwiHubSides(
            order: ["view"],
            enabled: ["view": false]
        )
        // The overview's parts are absent at the default (#4460).
        settings.kiwiHubSpaceParts.set([])
        settings.kiwiHubWindowRules.set(.search, at: Self.windowRule)
        settings.kiwiHubWindowRules.setExtra(.list)
        // KiwiVision's maximize is absent while off (#3064).
        settings.visionMaximize = .full
        // Text and lists off their default, or a lost one reads as set.
        settings.spaceTransition = other(settings.spaceTransition)
        settings.spaceScrollTransition = other(settings.spaceScrollTransition)
        settings.newSpaceMode = other(settings.newSpaceMode)
        settings.visionAppearance = other(settings.visionAppearance)
        settings.visionFadeCurve = other(settings.visionFadeCurve)
        settings.visionNeverDimmed = ["com.x"]
        settings.visionLenses = [VisionLens(name: "Writing")]
        settings.hyperKey = .capsLock
        settings.spaceOverviewSize = .points(300)
        settings.spaceOverviewScreens = other(settings.spaceOverviewScreens)
        return settings
    }

    private func other<Value: CaseIterable & Equatable>(
        _ value: Value
    ) -> Value {
        Value.allCases.first { $0 != value } ?? value
    }

    @Test("every member is one leaf of its gui.json group")
    func everyMemberIsALeaf() {
        // `animationPaceStored` is where the group is, not a value
        // (#3237), so it is no leaf. KiwiHub's keys are one member and
        // a leaf per key (#2600), its sides one and a leaf per side
        // beside their order (#4166),
        // and the window rules one, the extra windows' own (#4526).
        let members = Mirror(reflecting: AppWideSettings()).children
            .filter { $0.label != "animationPaceStored" }.count
        #expect(members > 0)
        #expect(
            AppWideSettings.everyLeaf.count
                == members - 2 + KiwiHubKey.allCases.count
                + KiwiHubSide.allCases.count + 1
        )
        #expect(
            Set(leaves(full.groupsJSON))
                .subtracting(AppWideSettings.everyLeaf)
                == [Self.windowRulePath]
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
            // Vacuity: at its default, a dropped value looks kept. The
            // quit layout has one value.
            #expect(
                KeepPointer.value(at: path, in: plain.groupsJSON) != moved
                    || (path == ["quit", "layout"]
                        && QuitLayoutStyle.allCases.count == 1),
                "\(path)"
            )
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
