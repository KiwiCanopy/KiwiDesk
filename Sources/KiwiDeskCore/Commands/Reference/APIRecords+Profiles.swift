/// The records of the profile, screen setup and Desktop binding
/// verbs (#1033).
extension APIReference {
    static let profileRecords: [String: APIRecord] = [
        "save_profile": APIRecord(
            "Saves the current configuration to a profile, which "
                + "claims the connected screen setup; another existing "
                + "profile's own values are replaced.",
            .text("name")
        ),
        "load_profile": APIRecord(
            "Loads a profile; claims the connected setup at a known "
                + "count, else places Spaces as suggested.",
            .text("name")
        ),
        "rename_profile": APIRecord(
            "Renames a saved profile; refuses a name another profile "
                + "has.",
            .text("name"),
            .text("new_name")
        ),
        "copy_profile": APIRecord(
            "Copies a saved profile under a free name; the copy holds "
                + "no screen setup until it is loaded.",
            .text("name"),
            .text("new_name")
        ),
        KiwiCore.restoreStarterCommand: APIRecord(
            "Rebuilds the Starter for the connected screens and loads "
                + "it, as Settings' Restore… does."
        ),
        "delete_profile": APIRecord(
            "Deletes a saved profile.",
            .text("name")
        ),
        "set_default_profile": APIRecord(
            "Sets or, with a blank name, clears this Mac's default "
                + "profile for a screen count.",
            .text("name"),
            .integer("screen_count", optional: true)
        ),
        "list_profiles": APIRecord(
            "Lists every profile with the screen counts it knows and "
                + "those it is this Mac's default for."
        ),
        "get_profile_status": APIRecord(
            "Returns the active profile and whether it is dirty."
        ),
        "list_monitor_sets": APIRecord(
            "Lists every stored screen setup: screens, profile, its "
                + "screen counts, whether connected."
        ),
        "claim_monitor_set": APIRecord(
            "Gives a known screen setup, named by all its screen "
                + "fingerprints, to a profile.",
            .text("name"),
            .text("screen")
        ),
        "forget_monitor_set": APIRecord(
            "Forgets a stored screen setup, named by all its screen "
                + "fingerprints; refuses the connected one.",
            .text("screen")
        ),
        "bind_profile_to_desktop": APIRecord(
            "Binds a profile to a main-screen Desktop; screen "
                + "fingerprints after it scope it to that setup.",
            .desktop("desktop"),
            .text("profile"),
            .text("screen", optional: true)
        ),
        "unbind_profile_from_desktop": APIRecord(
            "Unbinds a Desktop: every profile, or only those of one "
                + "screen count or one screen setup.",
            .desktop("desktop"),
            .text("screen", optional: true)
        ),
    ]
}
