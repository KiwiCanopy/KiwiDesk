import KiwiDeskCore

/// What Restore Defaults takes from a tenth Space (#4530).
extension SettingsModel {
    /// The page's Go to Space row on the key the defaults now give the
    /// temporary Spaces, so the dialog can name the Space losing it;
    /// nil where that key goes to no Space the page still has.
    var spaceLosingItsKey: (combo: String, space: SpaceID)? {
        let row = config.shortcutBase.rebased(
            DefaultKeybindings.temporarySpaceRow()
        )
        let key = KeyCombo.parse(row.combo)
        let rows = config.layers.first { $0.isDefault }?.bindings ?? []
        let orphans = orphanLuaInDefaultLayer
        for held in rows
        where KeyCombo.parse(held.combo) == key && !orphans.contains(held.lua)
        {
            guard let target = SpaceLuaArg.target(of: held.lua),
                target.verb == SpaceLuaArg.Call.focus.rawValue
            else { continue }
            return (row.combo, target.space)
        }
        return nil
    }
}
