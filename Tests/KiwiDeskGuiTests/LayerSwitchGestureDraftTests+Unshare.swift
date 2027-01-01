import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A layer that stops being shared takes the shared gestures that switch
/// to it along (#4574).
extension LayerSwitchGestureDraftTests {
    @Test(
        "a new profile gets no gesture to a layer that is not shared",
        arguments: [false, true]
    )
    func unsharedLayerTakesItsGestures(homeLeaves: Bool) throws {
        let row = LayerGestureKey(KeyLayer.defaultName, tap).spelling
        var gestures = onTap(switchTo("Coding"))
        gestures["Coding"] = GestureMap([tap: .bound(other)])
        let model = try model(gestures)
        try #require(model.encodedReach?.gestures.base[row] != nil)
        model.setLayerAllProfiles("Coding", false)
        if homeLeaves { model.setLayerProfile("Coding", "Home", false) }
        let files = try #require(model.encodedReach)
        #expect(files.gestures.base[row] == nil)
        #expect(try stored(model, "Work") == switchTo("Coding"))
        #expect(
            try stored(model, "Home")
                == (homeLeaves ? nil : switchTo("Coding"))
        )
        // A profile that joins later still gets the layer's gestures.
        #expect(
            files.gestures.base[LayerGestureKey("Coding", tap).spelling]
                == other
        )
        try #require(model.saveRuleReach() == .landed)
        let base = model.core.guiConfigStore.load()?.gesture
        #expect(base?[KeyLayer.defaultName][tap] == nil)
    }
}
