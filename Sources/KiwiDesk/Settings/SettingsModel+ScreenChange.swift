import KiwiDeskCore

/// A screen change under an open Settings window. The draft holds
/// one screen count's pins, read in the order `reload` took
/// (`ScreenNumbering.seeded`); once Core has settled the change
/// (`monitor_change`) a new base order would read them as another
/// count's, every pinned Space "waiting for a screen".
extension SettingsModel {
    /// Re-reads the draft's pins where the screens moved under it: a
    /// clean draft reloads, a dirty one takes the target's pins for
    /// the new screens and keeps each pin it edited on a screen still
    /// connected. Then the profile refresh every screen change takes.
    func screensSettled() {
        guard let seeded = screenNumbering.seeded,
            seeded != baseScreenOrder
        else { return refreshProfiles() }
        guard isDirty else { return reload() }
        rebasePins(from: screenNumbering.draft ?? seeded)
        refreshProfiles()
    }

    /// The draft's pins on the new screens: the target's own as the
    /// clean side, the draft's edits carried by the screen they name.
    /// A renumber of the old screens goes with them.
    private func rebasePins(from old: ScreenOrder) {
        let fresh = targetPins()
        screenNumbering.draft = nil
        screenNumbering.seeded = baseScreenOrder
        var pins = fresh
        let spaces = Set(config.spacePins.keys)
            .union(cleanConfig.spacePins.keys)
        for space in spaces
        where config.spacePins[space] != cleanConfig.spacePins[space] {
            guard let edited = config.spacePins[space] else {
                pins[space] = nil
                continue
            }
            if let screen = old.runtimeKey(of: edited),
                let slot = screenOrder.slot(of: screen)
            {
                pins[space] = slot
            }
        }
        cleanConfig.spacePins = fresh
        config.spacePins = pins
        if let name = editingProfile {
            placementEditable =
                (try? core.profiles.read(name: name))?
                .set(matching: displays.map(\.fingerprint)) != nil
        }
        recomputeDirty()
    }

    /// The target's stored pins on the connected screens, as `reload`
    /// seeds them.
    private func targetPins() -> [SpaceID: ScreenSlotKey] {
        guard let name = editingProfile else { return core.livePins }
        return (try? core.loadGuiConfig(editing: name))?.spacePins ?? [:]
    }
}
