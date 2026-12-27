import AppKit
import Sparkle

/// Custom Sparkle user driver ensuring prompts come to front without Dock
/// bouncing (#1011), and handing a found update to KiwiDesk's own
/// window (#1542): each override below routes a phase to that
/// window while one is open and defers to Sparkle otherwise.
/// A user's check, "up to date" (#1849) and its failure (#3903)
/// are the window's too; any other no-update reason keeps
/// Sparkle's own wording.
@MainActor
final class UpdatePromptDriver: SPUStandardUserDriver {
    /// The policy the driver answers from, typed — Sparkle holds
    /// its delegate weakly and untyped.
    let prompts: UpdatePromptPolicy
    /// Every item of the appcast Sparkle last loaded: the source
    /// of "everything since your version".
    var loadedItems: [SUAppcastItem] = []
    /// Starts a user-initiated check; Try Again's door.
    var startCheck: () -> Void = {}
    /// Owes the user's check at the cycle's end, one-shot; a setter
    /// guarantees Sparkle's cycle ends after it (gui-updates.md).
    var checksAtCycleEnd = false
    /// The one update window on screen (#1849), replaced only
    /// through `replace(with:presenting:)`.
    var current: UpdateWindowSlot? {
        didSet {
            let was = oldValue?.isAnswer ?? false
            let isAnswer = current?.isAnswer ?? false
            if was != isAnswer { onAnswerOpen(isAnswer) }
            onMenuStepChanged()
        }
    }
    /// A not-found answer waiting on its list.
    var pendingUpToDate: PendingUpToDate?
    /// Where the window's own Install records its notes as read;
    /// nil keeps a test's driver off the real defaults.
    var seenRecord: WhatsNewRecord?
    /// Which offers this Mac has shown (#4305); nil keeps a test's
    /// driver off the real defaults.
    var shownRecord: UpdateShownRecord?
    /// The popup's one panel, and the icon it hangs from.
    let popupHost = UpdatePopupHost()
    /// The next check's window, or the offer Sparkle resumes without
    /// one, is the popup; one-shot, and gone with its cycle.
    var checksFromIcon = false
    /// Told as Try Again re-sends a quit (`UpdateSession.onRetryQuit`).
    var onRetryQuit: () -> Void = {}
    /// Fetches "Next on my list" while an offer is open, so the
    /// relaunch carries it (#1813). `SparkleUpdater` wires it; nil
    /// keeps a test's driver offline.
    var fetchNext: (() async -> NextOnMyList?)?
    /// The open offer's fetch, cancelled with its window; a test
    /// awaits it.
    var nextFetch: Task<Void, Never>?
    /// What that fetch returned.
    var offeredNext: NextOnMyList?
    /// Puts an update window on screen; a test records it instead.
    var presents: (UpdateWindowSlot) -> Void = { $0.present() }
    /// Takes one down; a test records the order against `presents`.
    var closes: (UpdateWindowSlot) -> Void = { $0.close() }
    /// Whether the offer's window is up (#4305); a test, which
    /// puts none up, answers it.
    var isOpen: (HeldUpdateOffer) -> Bool = { $0.isOpen }
    /// Whether the user can see it: up, and not wholly covered.
    var isInSight: (HeldUpdateOffer) -> Bool = { $0.isInSight }
    /// Told whenever `menuStep` may have changed, so the quick
    /// menu's open row follows (#4305).
    var onMenuStepChanged: () -> Void = {}
    /// Told as the answer opens and closes, so Settings narrates it
    /// while Sparkle's session waits on the window's Done.
    var onAnswerOpen: (Bool) -> Void = { _ in }
    /// Told as a failed check's window opens (#3903), so Settings
    /// stops narrating a check while Sparkle waits on its OK.
    var onCheckFailed: (any Error) -> Void = { _ in }
    /// Replaces Sparkle's modal error alert in a test, which would
    /// otherwise block the run; nil is Sparkle's own.
    var sparkleError: ((any Error, @escaping () -> Void) -> Void)?
    /// Replaces Sparkle's modal no-update alert in a test; nil is
    /// Sparkle's own.
    var sparkleNotFound: ((any Error, @escaping () -> Void) -> Void)?
    /// Replaces Sparkle's own ready-to-install prompt in a test,
    /// for the same reason; nil is Sparkle's own.
    var sparkleReadyToInstall: (() -> SPUUserUpdateChoice)?

    init(hostBundle: Bundle, delegate: UpdatePromptPolicy) {
        prompts = delegate
        super.init(hostBundle: hostBundle, delegate: delegate)
    }

    override func showUpdateFound(
        with appcastItem: SUAppcastItem,
        state: SPUUserUpdateState,
        reply: @escaping (SPUUserUpdateChoice) -> Void
    ) {
        guard !appcastItem.isInformationOnlyUpdate else {
            guard !retryAbandoned else { return reply(.dismiss) }
            // Sparkle's own alert answers; it is modal, so nothing
            // under it can take the focus back.
            replace(with: nil)
            return super.showUpdateFound(
                with: appcastItem,
                state: state,
                reply: reply
            )
        }
        showUpdateFound(
            appcastItem,
            userInitiated: state.userInitiated,
            stage: state.stage,
            reply: reply
        )
    }

    /// "You're up to date" in the window (#1849), the list fetched
    /// first while Sparkle's Checking window stays up. Every other
    /// no-update reason — a system too old, say — keeps Sparkle's
    /// explanation.
    override func showUpdateNotFoundWithError(
        _ error: any Error,
        acknowledgement: @escaping () -> Void
    ) {
        guard !retryAbandoned else { return acknowledgement() }
        guard Self.isUpToDate(error) else {
            replace(with: nil)
            if let sparkleNotFound {
                return sparkleNotFound(error, acknowledgement)
            }
            return super.showUpdateNotFoundWithError(
                error,
                acknowledgement: acknowledgement
            )
        }
        awaitUpToDate(acknowledgement: acknowledgement)
    }

    override func showUpdateInFocus() {
        if !focusOpenWindow() { super.showUpdateInFocus() }
    }

    override func showUserInitiatedUpdateCheck(
        cancellation: @escaping () -> Void
    ) {
        guard let held, held.session.retry == .checking else {
            return showChecking(cancellation: cancellation)
        }
        held.session.checkStarted(cancellation: cancellation)
    }

    /// Restores app activation when the download starts (#1011):
    /// the Install click closes Sparkle's alert BEFORE the
    /// completion block runs, deactivating a now window-less
    /// accessory app. After `super`, so the status window exists
    /// when the app is raised. Our own window stays open through
    /// the click, so it needs neither.
    override func showDownloadInitiated(
        cancellation: @escaping () -> Void
    ) {
        if let held {
            return held.session.downloadStarted(
                cancellation: cancellation
            )
        }
        super.showDownloadInitiated(cancellation: cancellation)
        // Forcing (#1170): runs after the click that closed
        // Sparkle's alert, with no user event in hand.
        NSApp.activate(ignoringOtherApps: true)
    }

    override func showDownloadDidReceiveExpectedContentLength(
        _ expectedContentLength: UInt64
    ) {
        guard let held else {
            return super.showDownloadDidReceiveExpectedContentLength(
                expectedContentLength
            )
        }
        held.session.downloadExpects(expectedContentLength)
    }

    override func showDownloadDidReceiveData(ofLength length: UInt64) {
        guard let held else {
            return super.showDownloadDidReceiveData(ofLength: length)
        }
        held.session.downloadReceived(length)
    }

    override func showDownloadDidStartExtractingUpdate() {
        guard let held else {
            return super.showDownloadDidStartExtractingUpdate()
        }
        held.session.preparing()
    }

    /// Sparkle's cycle ended — the one moment Try Again's check
    /// can start (`SPUUpdater` allows a new session from here).
    func updateCycleFinished() {
        if checksAtCycleEnd {
            checksAtCycleEnd = false
            return startCheck()
        }
        checksFromIcon = false
        held?.session.cycleEnded()
    }

    /// Preparing draws an indeterminate bar, so the window reads
    /// nothing from the extraction's progress.
    override func showExtractionReceivedProgress(_ progress: Double) {
        guard held == nil else { return }
        super.showExtractionReceivedProgress(progress)
    }

    /// Our own window holds Sparkle's question until Install and
    /// Relaunch, and stays where it is (#4305, `stepChanged`).
    /// Sparkle's own prompt comes forward (#1011). That
    /// depends on `UpdatePromptPolicy` refusing the minimize
    /// button — a parked window is the one state activation
    /// cannot recover.
    override func showReady(
        toInstallAndRelaunch reply:
            @escaping (SPUUserUpdateChoice) -> Void
    ) {
        if let held {
            return held.session.ready(reply: reply)
        }
        if let sparkleReadyToInstall {
            return reply(sparkleReadyToInstall())
        }
        // Forcing (#1170): reached asynchronously, no user event.
        NSApp.activate(ignoringOtherApps: true)
        super.showReady(toInstallAndRelaunch: reply)
    }

    override func showInstallingUpdate(
        withApplicationTerminated applicationTerminated: Bool,
        retryTerminatingApplication: @escaping () -> Void
    ) {
        guard let held else {
            return super.showInstallingUpdate(
                withApplicationTerminated: applicationTerminated,
                retryTerminatingApplication: retryTerminatingApplication
            )
        }
        held.session.installing(
            retryTermination: applicationTerminated
                ? nil : retryTerminatingApplication
        )
    }

    /// A failure holds Sparkle's acknowledgement until the window
    /// answers it: after the offer, its Later or Try Again; during
    /// a user's check, the failed check's OK or Try Again (#3903).
    /// Any other failure — no window open — stays Sparkle's.
    override func showUpdaterError(
        _ error: any Error,
        acknowledgement: @escaping () -> Void
    ) {
        if checking != nil {
            return showCheckFailed(
                error,
                acknowledgement: acknowledgement
            )
        }
        guard let held, held.session.phase != .found else {
            if let sparkleError {
                return sparkleError(error, acknowledgement)
            }
            return super.showUpdaterError(
                error,
                acknowledgement: acknowledgement
            )
        }
        held.session.failed(acknowledgement: acknowledgement)
        // A closed window stays closed: the mark says it (#4305).
        if isOpen(held) { presentWindow() }
    }

    /// Sparkle's session ended: whatever it held ends with it — a
    /// pending answer unacknowledged, since its session is gone —
    /// save an offer kept for Try Again.
    override func dismissUpdateInstallation() {
        pendingUpToDate?.fetch.cancel()
        pendingUpToDate = nil
        if let held {
            if !held.session.dismissed() { replace(with: nil) }
        } else {
            replace(with: nil)
        }
        super.dismissUpdateInstallation()
    }
}
