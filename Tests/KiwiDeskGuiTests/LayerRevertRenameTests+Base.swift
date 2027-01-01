import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// "Shortcuts use" beside a layer's delete: Coding's switch to Other
/// holds the `✦` chord and gesture that its focus row would take.
extension LayerRevertRenameTests {
    /// Home has the switch, so its row and its gesture stay (#4579).
    @Test(
        "a delete here and a base switch leave another profile its rows",
        arguments: [false, true]
    )
    func deleteHereAndSwitchStaysHere(deletedFirst: Bool) throws {
        let kept = try makeModel()
        kept.setShortcutBase(.hyper)
        let model = try makeModel()
        if deletedFirst { model.deleteLayer("Other", .here) }
        model.setShortcutBase(.hyper)
        if !deletedFirst { model.deleteLayer("Other", .here) }
        let (now, want) = try (state(model), state(kept))
        #expect(now[1] == want[1], "the shared rows")
        #expect(now[3] == want[3], "Home's rows")
        #expect(now[2] == now[0], "Work saves its page")
        let files = try #require(model.encodedReach)
        let other = try #require(kept.encodedReach)
        #expect(
            files.gestures.resolved(for: "Home")
                == other.gestures.resolved(for: "Home")
        )
        let page = RuleReachTable<GestureAction>.gestureSeedsUnder(
            model.config.gesture,
            shortcutBase: model.config.shortcutBase
        )
        #expect(files.gestures.resolved(for: "Work") == page)
    }

    /// Before the draft, so the page never had the switch.
    @Test("the same where the profile left the layer out long ago")
    func savedDeleteThenSwitch() throws {
        let kept = try makeModel()
        kept.setShortcutBase(.hyper)
        let model = try makeModel()
        model.deleteLayer("Other", .here)
        try #require(model.saveRuleReach() == .landed)
        model.reload()
        model.setShortcutBase(.hyper)
        #expect(try state(model)[1] == state(kept)[1])
        #expect(try state(model)[3] == state(kept)[3])
        #expect(
            model.encodedReach?.gestures.resolved(for: "Home")
                == kept.encodedReach?.gestures.resolved(for: "Home")
        )
    }

    @Test(
        "the base's ↺ gives untouched gestures back as saved",
        arguments: [RuleRemoval.here, .everywhere],
        [false, true]
    )
    func baseRevertKeepsGestures(
        removal: RuleRemoval,
        deletedFirst: Bool
    ) throws {
        let kept = try makeModel()
        kept.deleteLayer("Other", removal)
        let model = try makeModel()
        if deletedFirst { model.deleteLayer("Other", removal) }
        model.setShortcutBase(.hyper)
        if !deletedFirst { model.deleteLayer("Other", removal) }
        model.takeTheirs(.shortcuts(.shortcutBase))
        #expect(model.config.gesture == kept.config.gesture)
    }

    @Test(
        "a delete after the base switch reads as the delete alone",
        arguments: [RuleRemoval.here, .everywhere]
    )
    func deleteAfterTheBase(removal: RuleRemoval) throws {
        let model = try makeModel()
        model.setShortcutBase(.hyper)
        model.deleteLayer("Other", removal)
        #expect(model.savedGestures() == model.config.gesture)
        let was = try state(model)
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "Coding" }
        )
        let row = try #require(
            model.config.layers[at].bindings.firstIndex { $0.lua == left }
        )
        model.config.layers[at].bindings[row].combo = "ctrl+alt+p"
        model.revertBinding(layer: "Coding", lua: left)
        #expect(try state(model) == was)
    }

    /// Home's row stays shared, so its way back is the shared one (#4579).
    @Test("a base switch there and back leaves another profile its rows")
    func thereAndBackKeepsHome() throws {
        let model = try makeModel()
        model.setLayerProfile("Other", "Home", false)
        model.deleteLayer("Other", .here)
        try #require(model.saveRuleReach() == .landed)
        model.reload()
        let was = try state(model)
        let home = try #require(model.encodedReach).gestures
            .resolved(for: "Home")
        for base in [ShortcutBase.hyper, .standard] {
            model.setShortcutBase(base)
            try #require(model.saveRuleReach() == .landed)
            model.reload()
        }
        #expect(try state(model)[3] == was[3])
        #expect(model.encodedReach?.gestures.resolved(for: "Home") == home)
    }

    /// The base moved a row and a gesture onto the switch's chord only
    /// because the switch was gone.
    @Test(
        "a layer's ↺ after a base switch is the base switch alone",
        arguments: [RuleRemoval.here, .everywhere],
        [false, true]
    )
    func revertAfterTheBase(removal: RuleRemoval, renamed: Bool) throws {
        let kept = try makeModel()
        kept.setShortcutBase(.hyper)
        if renamed { kept.renameLayer("Coding", to: "Code") }
        let model = try makeModel()
        model.deleteLayer("Other", removal)
        model.setShortcutBase(.hyper)
        if renamed { model.renameLayer("Coding", to: "Code") }
        model.revertLayer(stored: "Other", page: nil)
        try expectSame(model, kept)
    }

    func expectSame(_ model: SettingsModel, _ kept: SettingsModel) throws {
        #expect(try state(model) == state(kept))
        #expect(model.config.gesture == kept.config.gesture)
        let (now, want) = (model.encodedReach, kept.encodedReach)
        for name in ["Work", "Home"] {
            #expect(
                now?.gestures.resolved(for: name)
                    == want?.gestures.resolved(for: name)
            )
        }
        #expect(model.reachEdits == kept.reachEdits)
    }
}
