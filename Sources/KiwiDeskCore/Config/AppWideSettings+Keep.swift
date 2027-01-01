import Foundation

extension AppWideSettings {
    /// The app-wide values as `gui.json` stores them, group by
    /// group (#1685): the keep document's `app_wide` root, so a
    /// change report names a value by its stored key.
    /// `AppWideKeepGroupsTests` holds every member to a leaf here.
    var groupsJSON: JSONValue {
        let groups = Groups(
            refusal: refusal,
            quit: quit,
            desktop: desktop,
            space: space,
            mode: mode,
            tiling: tiling,
            kiwivision: vision,
            hyper: hyper,
            kiwihub: kiwihub,
            modifier: modifier,
            spaceOverview: spaceOverview,
            animations: animations
        )
        return JSONValue(encoding: groups) ?? .object([:])
    }

    /// These values with each leaf in `leaves` set, or removed where
    /// nil, through the config's own decoder (#4461); nil where that
    /// decoder refuses the result. A leaf already at its value changes
    /// nothing, so the live values pass through a keep untouched.
    func patched(_ leaves: [[String]: JSONValue?]) -> AppWideSettings? {
        let before = groupsJSON
        var root = before
        for (path, value) in leaves {
            root = KeepPointer.setting(value, at: path, in: root)
        }
        guard root != before else { return self }
        guard let data = try? JSONEncoder().encode(root),
            let groups = try? JSONDecoder().decode(Groups.self, from: data)
        else { return nil }
        return AppWideSettings(
            refusal: groups.refusal,
            quit: groups.quit,
            desktop: groups.desktop,
            space: groups.space,
            mode: groups.mode,
            tiling: groups.tiling,
            vision: groups.kiwivision,
            hyper: groups.hyper,
            kiwihub: groups.kiwihub,
            modifier: groups.modifier,
            spaceOverview: groups.spaceOverview,
            animations: groups.animations
        )
    }

    /// The maps whose keys are the user's own, such as an app or a
    /// window title (#4526): `everyLeaf` cannot name their leaves, and
    /// the exported log's header counts them.
    static let openKeyed: Set<ArraySlice<String>> = [
        ["kiwihub", KiwiHub.CodingKeys.windowRule.rawValue]
    ]

    /// Every leaf a group can hold but `openKeyed`'s, those absent
    /// at their default included: a cleared KiwiHub key is still a
    /// setting. A member left out while at its default joins here
    /// (`AppWideKeepGroupsTests` ▸ `everyMemberIsALeaf`).
    static let everyLeaf = Set(
        KeepPointer.diff(.object([:]), filled.groupsJSON)
    )

    /// The values with every member set that is left out while at its
    /// default: what `everyLeaf` and the exported log's header
    /// (`KiwiCore.headerSchemas`) read the stored shape from.
    static let filled: AppWideSettings = {
        var settings = AppWideSettings()
        for key in KiwiHubKey.allCases {
            settings.kiwiHubKeys[key] = "control+n"
        }
        let sides = KiwiHubSide.allCases.map(\.rawValue)
        settings.kiwiHubSides = KiwiHubSides(
            order: sides,
            enabled: Dictionary(uniqueKeysWithValues: sides.map { ($0, true) })
        )
        settings.kiwiHubSpaceParts.set([.layout])
        settings.kiwiHubWindowRules.setExtra(.list)
        settings.visionMaximize = .full
        return settings
    }()

    /// A group a removal emptied is absent, so each is optional.
    private struct Groups: Codable {
        let refusal: Refusal?
        let quit: Quit?
        let desktop: Desktop?
        let space: Space?
        let mode: Mode?
        let tiling: Tiling?
        let kiwivision: Vision?
        let hyper: Hyper?
        let kiwihub: KiwiHub?
        let modifier: Modifier?
        let spaceOverview: SpaceOverview?
        let animations: Animations?

        enum CodingKeys: String, CodingKey {
            case refusal, quit, desktop, space, mode, tiling, kiwivision
            case hyper, kiwihub, modifier, animations
            case spaceOverview = "space_overview"
        }
    }
}
