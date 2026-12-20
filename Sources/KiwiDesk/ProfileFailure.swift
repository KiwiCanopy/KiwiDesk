import AppKit
import KiwiDeskCore

/// What a reader is told about a profile act that did not go as asked
/// (#4089, #4119): Settings shows `message` on its warning line, every
/// surface without one the alert.
struct ProfileFailure: Equatable {
    let title: String
    let message: String
}

@MainActor
extension ProfileFailure {
    /// A failed claim is a load that landed, so it never reads as one
    /// that failed.
    static func load(
        _ error: any Error,
        in profiles: ProfileManager
    ) -> ProfileFailure {
        if let claim = error as? ProfileClaimFailed {
            return ProfileFailure(
                title: setupKeptTitle,
                message: ProfileClaimText.loaded(claim, in: profiles)
            )
        }
        return ProfileFailure(
            title: L("profiles.load_failed.title", "Couldn't Load Profile"),
            message: L(
                "profiles.load_failed",
                "Loading failed: %1$@",
                NewerFormatText.detail(error)
            )
        )
    }

    /// KiwiHub's Save as New, landed while another profile kept the
    /// screen setup.
    static func saved(
        _ claim: ProfileClaimFailed,
        in profiles: ProfileManager
    ) -> ProfileFailure {
        ProfileFailure(
            title: setupKeptTitle,
            message: ProfileClaimText.saved(claim, in: profiles)
        )
    }

    private static var setupKeptTitle: String {
        L(
            "profiles.load_failed.setup_kept.title",
            "Couldn't Update the Other Profile"
        )
    }

    /// Keep, from either Layout menu.
    static func keepLayout(_ error: any Error) -> ProfileFailure {
        ProfileFailure(
            title: L("menu.layout.save_failed.title", "Couldn't Save Layout"),
            message: savingFailed(NewerFormatText.detail(error))
        )
    }

    static func delete(_ error: any Error) -> ProfileFailure {
        ProfileFailure(
            title: L(
                "profiles.delete_failed.title",
                "Couldn't Delete Profile"
            ),
            message: L(
                "profiles.delete_failed",
                "Deleting failed: %1$@",
                NewerFormatText.detail(error)
            )
        )
    }

    /// What a Settings Save's error says on the warning line: a failed
    /// claim is a Save that landed (#4087).
    static func saveMessage(
        _ error: any Error,
        in profiles: ProfileManager
    ) -> String {
        guard let claim = error as? ProfileClaimFailed else {
            return savingFailed(NewerFormatText.detail(error))
        }
        return ProfileClaimText.saved(claim, in: profiles)
    }

    /// The same for the Profiles page's screen setup pick (#4119).
    static func pickMessage(
        _ error: any Error,
        in profiles: ProfileManager
    ) -> String {
        guard let claim = error as? ProfileClaimFailed else {
            return savingFailed(NewerFormatText.detail(error))
        }
        return ProfileClaimText.picked(claim, in: profiles)
    }

    /// The frame of a save of which nothing landed.
    static func savingFailed(_ detail: String) -> String {
        L("profiles.save_failed", "Saving failed: %1$@", detail)
    }

    /// Runs the alert; the app comes forward, its caller's panel
    /// being closed or a small one.
    func present() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        NSApp.activate()
        alert.runModal()
    }
}
