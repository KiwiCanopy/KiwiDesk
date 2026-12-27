import Combine
import Foundation
import KiwiDeskCore
import Sparkle
import os

/// Diagnostic logger for update subsystem (`KiwiLog.subsystem`).
private let updaterLog = Logger(
    subsystem: KiwiLog.subsystem,
    category: "gui"
)

func logUpdater(_ message: String) {
    updaterLog.log("KiwiDesk: \(message, privacy: .public)")
}

/// In-app update channel protocol (#874).
@MainActor
protocol AppUpdating: AnyObject {
    /// Whether an update check can be started.
    var canCheckForUpdates: Bool { get }

    /// Initiates an update check. A scheduled offer waiting behind
    /// the gentle reminder (#1013), not yet downloaded, is answered
    /// Later and the check reads the feed afresh (#3139).
    func checkForUpdates()

    /// The user's own check (#4185): `checkForUpdates`' steps,
    /// reporting which one acted; one that cannot start a check
    /// brings an open update window forward or answers busy.
    func startUserCheck(activate: () -> Void) -> UpdateCheckAnswer

    /// Whether a scheduled update waits behind the gentle reminder
    /// (#1013) — the ONE home of that fact; consumers read it at
    /// render and never keep a copy.
    var updatePending: Bool { get }

    /// Set by the consumer; nudged on the main actor whenever
    /// `updatePending` changes (#1013). Inert updaters never nudge.
    var onUpdatePendingChanged: () -> Void { get set }

    /// The step of the offer KiwiDesk holds, nil while it holds
    /// none (#4305); read at render like `updatePending`.
    var updateStep: UpdateMenuStep? { get }

    /// Set by the consumer; nudged on the main actor whenever
    /// `updateStep` may have changed, download progress included.
    var onUpdateStepChanged: () -> Void { get set }

    /// The popup under the menu bar icon (#4305); nil where the
    /// channel holds no offer to draw.
    var popup: (any UpdatePopupChannel)? { get }

    /// What the channel last said (#1536) — an inert updater's
    /// store stays `unavailable`.
    var updates: UpdateStateStore { get }

    /// "What's new" after an update (#1542); nil where the channel
    /// is inert, so an unbundled run owes no notes.
    var whatsNew: WhatsNewCoordinator? { get }

    /// "Install updates automatically" (#1542): Sparkle downloads
    /// in the background and installs when KiwiDesk quits, never
    /// relaunching on its own. Stored by Sparkle, not the profile.
    var autoInstall: AutoInstallSetting { get }

    /// Set by the consumer; called when Sparkle is about to quit
    /// KiwiDesk and relaunch it into an update (#930). An
    /// automatic install never relaunches, so never calls it.
    var onWillRelaunch: () -> Void { get set }
}

/// Live Sparkle update controller (`UpdatePromptFocusTests`, #1011).
@MainActor
final class SparkleUpdater: AppUpdating {
    private let policy: UpdatePromptPolicy
    private let driver: UpdatePromptDriver
    private let updater: SPUUpdater
    let updates = UpdateStateStore()
    private let observer: UpdateCycleObserver
    let whatsNew: WhatsNewCoordinator?
    let autoInstall: AutoInstallSetting

    init() {
        let host = Bundle.main
        policy = UpdatePromptPolicy()
        driver = UpdatePromptDriver(
            hostBundle: host,
            delegate: policy
        )
        observer = UpdateCycleObserver(store: updates)
        observer.onAppcast = { [driver] in driver.loadedItems = $0 }
        observer.onCycleFinished = { [driver] in
            driver.updateCycleFinished()
        }
        updater = SPUUpdater(
            hostBundle: host,
            applicationBundle: host,
            userDriver: driver,
            delegate: observer
        )
        // One record: the window's Install writes what the next
        // launch reads, and the feed is the one Sparkle resolved.
        let record = WhatsNewRecord()
        driver.seenRecord = record
        driver.shownRecord = UpdateShownRecord()
        driver.fetchNext = { [updater] in
            guard let feed = updater.feedURL else { return nil }
            return await NextOnMyList.fetch(besideFeed: feed)
        }
        whatsNew = WhatsNewCoordinator(
            record: record,
            host: host,
            feedURL: { [updater] in updater.feedURL }
        )
        // On screen, not merely held: an update that waits holds no
        // notes back (#4305).
        whatsNew?.updateOfferOpen = { [driver] in driver.offerOpen }
        whatsNew?.frontsUpdateOffer = { [driver] in
            guard driver.offerOpen else { return false }
            return driver.focusOpenWindow()
        }
        // Sparkle takes the switch only while it checks on its own
        // (`allowsAutomaticUpdates`); both values are KVO.
        autoInstall = AutoInstallSetting(
            read: { [updater] in
                (
                    updater.automaticallyDownloadsUpdates,
                    updater.allowsAutomaticUpdates ? nil : .checksOff
                )
            },
            write: { [updater] in
                updater.automaticallyDownloadsUpdates = $0
            },
            changes: Publishers.Merge(
                updater.publisher(for: \.automaticallyDownloadsUpdates)
                    .map { _ in },
                updater.publisher(for: \.automaticallyChecksForUpdates)
                    .map { _ in }
            )
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
        )
        // Try Again's check: its failed window is still open, so it
        // goes past the bring-forward the click takes (#1849).
        driver.startCheck = { [weak self] in self?.startOwnCheck() }
        // Sparkle announces its relaunch once; a quit cancelled at
        // the unsaved-changes question withdrew that (#4345).
        driver.onRetryQuit = { [observer] in observer.onWillRelaunch() }
        driver.onAnswerOpen = { [updates, updater] open in
            updates.set(
                updates.state.after(
                    .answered(open: open),
                    lastChecked: updater.lastUpdateCheckDate
                )
            )
        }
        // Sparkle's abort comes only at the failed window's answer,
        // so the cycle's verdict is folded in as it opens (#3903).
        driver.onCheckFailed = { [updates, updater] error in
            updates.set(
                updates.state.after(
                    .checkFailed(error),
                    lastChecked: updater.lastUpdateCheckDate
                )
            )
        }
        do {
            try updater.start()
            // Until this session's first answer only the DATE of
            // the last check is known, never its verdict (#1536).
            updates.set(
                .notChecked(lastChecked: updater.lastUpdateCheckDate)
            )
        } catch {
            logUpdater(
                "updater failed to start: "
                    + error.localizedDescription
            )
        }
    }

    var canCheckForUpdates: Bool {
        updater.canCheckForUpdates
    }

    func checkForUpdates() {
        _ = checkSteps(canStart: true, activate: {})
    }

    func startUserCheck(activate: () -> Void) -> UpdateCheckAnswer {
        checkSteps(canStart: canCheckForUpdates, activate: activate)
    }

    private func checkSteps(
        canStart: Bool,
        activate: () -> Void
    ) -> UpdateCheckAnswer {
        // This door's check is the window's (#4305).
        driver.checksFromIcon = false
        return UpdateCheckSteps.run(
            canStart: canStart,
            activate: activate,
            // A parked scheduled offer may be stale: its check
            // starts once Sparkle's cycle ends (#3139).
            dropParked: driver.dropParkedOffer,
            // An open update window comes back instead (#1849).
            front: driver.focusOpenWindow,
            start: startOwnCheck
        )
    }

    private func startOwnCheck() {
        // `canCheckForUpdates` does not say a session is open.
        if updater.canCheckForUpdates, !updater.sessionInProgress {
            updates.set(updates.state.onOwnCheck)
        }
        updater.checkForUpdates()
    }

    var updatePending: Bool { policy.updatePending }

    var onUpdatePendingChanged: () -> Void {
        get { policy.onUpdatePendingChanged }
        set { policy.onUpdatePendingChanged = newValue }
    }

    var updateStep: UpdateMenuStep? { driver.menuStep }

    var popup: (any UpdatePopupChannel)? { driver }

    var onUpdateStepChanged: () -> Void {
        get { driver.onMenuStepChanged }
        set { driver.onMenuStepChanged = newValue }
    }

    var onWillRelaunch: () -> Void {
        get { observer.onWillRelaunch }
        set { observer.onWillRelaunch = newValue }
    }
}

extension AppUpdating {
    /// `startUserCheck` for a channel with no update window and no
    /// parked offer. Never a protocol default: a conformer that
    /// owns a window must not fall back to it unseen (#4185).
    func plainUserCheck(activate: () -> Void) -> UpdateCheckAnswer {
        UpdateCheckSteps.run(
            canStart: canCheckForUpdates,
            activate: activate,
            dropParked: { false },
            front: { false },
            start: checkForUpdates
        )
    }
}

/// Inert updater for tests and unbundled runs. The INERT default
/// is deliberate, not test-detection — the live object starts a
/// network channel and XPC services on construction, so an
/// unwired build greys the row rather than doing something
/// dangerous. Inverted polarity vs the hotkey seam (#565), whose
/// LIVE default exists because a forgotten injection there would
/// silently disable a feature; here it costs a visible grey.
/// tests-machine.md ▸ "one seam runs the OTHER way" owns the two-sided
/// guard this inversion requires (`UpdaterSeamGuardTests`).
@MainActor
final class NoUpdater: AppUpdating {
    var canCheckForUpdates: Bool { false }
    func checkForUpdates() {}
    func startUserCheck(activate: () -> Void) -> UpdateCheckAnswer {
        plainUserCheck(activate: activate)
    }
    var updatePending: Bool { false }
    var onUpdatePendingChanged: () -> Void = {}
    let updates = UpdateStateStore()
    var whatsNew: WhatsNewCoordinator? { nil }
    let autoInstall = AutoInstallSetting.inert()
    var updateStep: UpdateMenuStep? { nil }
    var popup: (any UpdatePopupChannel)? { nil }
    var onUpdateStepChanged: () -> Void = {}
    var onWillRelaunch: () -> Void = {}
}

/// Factory resolving active updater implementation (`UpdaterSeamGuardTests`).
@MainActor
enum AppUpdaterFactory {
    /// Which updater a copy gets.
    enum Choice: Equatable {
        /// Unbundled, or no feed in the bundle.
        case inert
        /// A package manager installs its updates (#2909).
        case managed(by: String)
        case sparkle
    }

    /// Sparkle only for a bundled copy with a feed that no package
    /// manager owns, since Sparkle replacing that copy would be
    /// undone (#2909).
    static func choice(bundled: Bool, manager: String?) -> Choice {
        guard bundled else { return .inert }
        return manager.map { .managed(by: $0) } ?? .sparkle
    }

    /// Whether `main` is a bundle with a feed to update from; a
    /// test desk never updates the bundle under it (#3121).
    static func isBundled(
        _ main: Bundle,
        testDesk: Bool = TestDesk.isActive
    ) -> Bool {
        !testDesk
            && main.bundleIdentifier != nil
            && main.object(forInfoDictionaryKey: "SUFeedURL") != nil
    }

    /// Builds the updater `choice` picks for the running copy.
    static func make() -> any AppUpdating {
        let main = Bundle.main
        let bundled = isBundled(main)
        let manager = ExternalUpdates.current(
            defaults: AppDefaults.store,
            bundlePath: main.bundlePath
        )
        switch choice(bundled: bundled, manager: manager) {
        case .inert: return NoUpdater()
        case .managed(let manager):
            return ManagedUpdater(
                manager: manager,
                host: main,
                record: WhatsNewRecord()
            )
        case .sparkle: return SparkleUpdater()
        }
    }
}
