import Foundation
import KiwiDeskCore

/// The channel of a copy a package manager installs (#2909): no
/// Sparkle, since the manager's next switch would undo its install,
/// but the same What's new after an update as a Sparkle copy
/// (#2911), read from the bundle's own feed.
@MainActor
final class ManagedUpdater: AppUpdating {
    var canCheckForUpdates: Bool { false }
    func checkForUpdates() {}
    func startUserCheck(activate: () -> Void) -> UpdateCheckAnswer {
        plainUserCheck(activate: activate)
    }
    var updatePending: Bool { false }
    var onUpdatePendingChanged: () -> Void = {}
    let updates: UpdateStateStore
    let whatsNew: WhatsNewCoordinator?
    let autoInstall: AutoInstallSetting
    var updateStep: UpdateMenuStep? { nil }
    var popup: (any UpdatePopupChannel)? { nil }
    var onUpdateStepChanged: () -> Void = {}
    var onWillRelaunch: () -> Void = {}

    /// `manager` names who installs updates, for the footer and the
    /// automatic-install row. No defaults: a test that left `record`
    /// out would write the runner's own defaults through `launched`.
    init(manager: String, host: Bundle, record: WhatsNewRecord) {
        updates = UpdateStateStore(.managed(by: manager))
        autoInstall = .inert(.managed(by: manager))
        whatsNew = WhatsNewCoordinator(
            record: record,
            host: host,
            feedURL: { Self.feedURL(of: host) }
        )
    }

    /// The feed Sparkle would read: a `SUFeedURL` default first, as
    /// Sparkle resolves it, else the bundle's. Production gives
    /// Sparkle no `feedURLString` delegate to diverge by
    /// (`ManagedUpdaterTests`).
    static func feedURL(
        of host: Bundle,
        defaults: UserDefaults = AppDefaults.store
    ) -> URL? {
        let spelled =
            defaults.string(forKey: "SUFeedURL")
            ?? host.object(forInfoDictionaryKey: "SUFeedURL") as? String
        return spelled.flatMap(URL.init(string:))
    }
}
