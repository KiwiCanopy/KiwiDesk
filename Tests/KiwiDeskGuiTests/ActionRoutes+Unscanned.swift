/// The actions no scan reaches (#4188).
extension ActionRoutes {
    /// Actions outside the three scans: a stored row or a call the
    /// patterns leave out, or one of several controls a verb covers.
    static let unscanned: [String: ActionRoute] = [
        "unbind a Desktop's profile": .verb("unbind_profile_from_desktop"),
        "a layer's icon": .verb("layer.set_icon"),
        "switch to a layer": .verb("switch_layer"),
        "a shortcut in any layer": .verb("shortcut.set"),
        "the profiles a row applies to": .verb("set_reach"),
        "the profiles a lens applies to": .verb("set_reach"),
        "Shortcuts use": .verb("set_shortcut_base"),
        "the setup tour": .verb("open_tour"),
        "the sync status": .verb("get_sync_status"),
        "keep the sync folder in step": .verb("set_sync_following"),
    ]
}
