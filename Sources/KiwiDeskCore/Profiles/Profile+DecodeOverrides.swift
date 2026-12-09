import Foundation

extension Profile {
    /// The sparse overrides' half of `init(from:)`: every one
    /// optional, so the decoder calls this once the rest is set.
    mutating func decodeOverrides(
        from container: KeyedDecodingContainer<CodingKeys>
    ) throws {
        layers = try container.decodeIfPresent(
            KeyLayerOverride.self,
            forKey: .layers
        )
        appRules = try container.decodeIfPresent(
            AppRuleOverride.self,
            forKey: .appRules
        )
        titledAppRules = try container.decodeIfPresent(
            AppRuleOverride.self,
            forKey: .titledAppRules
        )
        floatRules = try container.decodeIfPresent(
            RuleListOverride.self,
            forKey: .floatRules
        )
        ignoreRules = try container.decodeIfPresent(
            RuleListOverride.self,
            forKey: .ignoreRules
        )
        scrollGesture = try container.decodeIfPresent(
            ScrollGestureOverride.self,
            forKey: .scrollGesture
        )
        gesture = try container.decodeIfPresent(
            LayerGestures.self,
            forKey: .gesture
        )
        spaceHistory = try container.decodeIfPresent(
            SpaceHistoryKind.self,
            forKey: .spaceHistory
        )
        modeCycle = try ModeCycle.decodedIfPresent(
            container,
            forKey: .modeCycle
        )
        focusWrap = try container.decodeIfPresent(
            FocusWrap.self,
            forKey: .focusWrap
        )
        floatAutomatically = try container.decodeIfPresent(
            Bool.self,
            forKey: .floatAutomatically
        )
        tileRules = try container.decodeIfPresent(
            RuleListOverride.self,
            forKey: .tileRules
        )
        look = try container.decodeIfPresent(
            LookReference.self,
            forKey: .look
        )
        lensReach = try container.decodeIfPresent(
            [String: Bool].self,
            forKey: .lensReach
        )
        // Strict: a name is a lineup's id (#3821 ruling 4).
        lineups = try container.decodeIfPresent(
            [Lineup].self,
            forKey: .lineups
        )
        if let name = lineups?.duplicateName {
            throw DecodingError.dataCorruptedError(
                forKey: .lineups,
                in: container,
                debugDescription: "two lineups are named \(name)"
            )
        }
    }
}
