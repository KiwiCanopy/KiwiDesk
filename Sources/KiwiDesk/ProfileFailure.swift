import AppKit
import KiwiDeskCore

/// What a reader is told about a profile load or delete that did not
/// go as asked (#4089): Settings shows `message` on its warning line,
/// KiwiHub and the Config Issues panel the alert.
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
                title: L(
                    "profiles.load_failed.setup_kept.title",
                    "Couldn't Update the Other Profile"
                ),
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
