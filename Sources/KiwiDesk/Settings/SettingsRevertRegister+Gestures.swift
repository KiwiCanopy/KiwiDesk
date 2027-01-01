import KiwiDeskCore

/// The gesture rows' writer (#3183).
extension SettingsRevertRegister {
    /// A gesture row back to the baseline: every key its instance
    /// names — a re-key's two together — or the whole map for a row
    /// that names none (#3183), each key's reach settling with it
    /// (#3225).
    static let gestureRow = RevertWriter(
        paths: ["config.gesture"]
    ) { model, instance in
        let saved = model.savedGestures()
        guard let row = instance.flatMap(GestureRowInstance.init) else {
            model.config.gesture = saved
            settle(model, .gesture, nil)
            return
        }
        for key in row.keys {
            model.config.gesture[key.layer][key.key] =
                saved[key.layer][key.key]
            settle(model, .gesture, key.spelling)
        }
    }
}
