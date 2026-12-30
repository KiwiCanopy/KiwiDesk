/// The profile verbs of `commands`, its last block.
extension APIReference {
    static let profileCommands: [(lua: String, command: String)] =
        [
            ("save_profile", "save_profile"),
            ("load_profile", "load_profile"),
            ("rename_profile", "rename_profile"),
            ("copy_profile", "copy_profile"),
            ("delete_profile", "delete_profile"),
            ("set_default_profile", "set_default_profile"),
            ("list_profiles", "list_profiles"),
            ("get_profile_status", "get_profile_status"),
            ("list_monitor_sets", "list_monitor_sets"),
            ("claim_monitor_set", "claim_monitor_set"),
            ("forget_monitor_set", "forget_monitor_set"),
            ("bind_profile_to_desktop", "bind_profile_to_desktop"),
            (
                "unbind_profile_from_desktop",
                "unbind_profile_from_desktop"
            ),
        ]
}
