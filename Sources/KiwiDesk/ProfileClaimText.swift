import KiwiDeskCore

/// The sentences of a profile that landed while another one kept the
/// screen setup (#4087): whole sentences, since a "… failed: %1$@"
/// frame would deny the part that worked.
@MainActor
enum ProfileClaimText {
    static func saved(
        _ claim: ProfileClaimFailed,
        in profiles: ProfileManager
    ) -> String {
        L(
            "profiles.save_failed.setup_kept",
            "“%1$@” was saved, but this screen setup couldn't be "
                + "removed from “%2$@”, so either one may load on it. "
                + "KiwiDesk tries again the next time you save. %3$@",
            shown(claim.claimant, in: profiles),
            shown(claim.holder, in: profiles),
            NewerFormatText.detail(claim.cause)
        )
    }

    static func loaded(
        _ claim: ProfileClaimFailed,
        in profiles: ProfileManager
    ) -> String {
        L(
            "profiles.load_failed.setup_kept",
            "“%1$@” was loaded, but this screen setup couldn't be "
                + "removed from “%2$@”, so either one may load on it. "
                + "KiwiDesk tries again the next time you load or save "
                + "“%1$@”. %3$@",
            shown(claim.claimant, in: profiles),
            shown(claim.holder, in: profiles),
            NewerFormatText.detail(claim.cause)
        )
    }

    /// The Profiles page's pick, which may be for a profile that is not
    /// loaded: no Save of that one claims again, so it names the two
    /// acts that do (#4119).
    static func picked(
        _ claim: ProfileClaimFailed,
        in profiles: ProfileManager
    ) -> String {
        L(
            "profiles.pick_failed.setup_kept",
            "“%1$@” now has this screen setup, but it couldn't be "
                + "removed from “%2$@”, so either one may load on it. "
                + "With this setup connected, KiwiDesk tries again the "
                + "next time you load “%1$@”, or save it while it's "
                + "loaded. %3$@",
            shown(claim.claimant, in: profiles),
            shown(claim.holder, in: profiles),
            NewerFormatText.detail(claim.cause)
        )
    }

    /// A profile's name as a reader sees it: a Starter file reads by
    /// the Starter's one name (#3644).
    private static func shown(
        _ name: String,
        in profiles: ProfileManager
    ) -> String {
        (try? profiles.read(name: name))?.isStarterSetup == true
            ? ProfilesSection.starterName : name
    }
}
