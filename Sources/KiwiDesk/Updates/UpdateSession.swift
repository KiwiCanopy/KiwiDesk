import Combine
import Foundation
import Sparkle

/// One update offer's lifetime in the window: the phase it draws
/// and the Sparkle handles its buttons answer. The driver feeds
/// Sparkle's callbacks in; the view calls the actions.
@MainActor
final class UpdateSession: ObservableObject {
    @Published private(set) var phase: UpdateWindowPhase {
        didSet {
            let step = UpdateMenuStep(phase)
            if step != UpdateMenuStep(oldValue) { onStepChanged() }
        }
    }
    /// "Next on my list", once the offer's fetch lands and while
    /// it is current (#1849).
    @Published var next: NextOnMyList?

    /// A Try Again after a failed download: Sparkle ends the
    /// failed session and a fresh check re-finds the update,
    /// which the window then downloads without asking again.
    enum Retry: Equatable {
        case none
        /// The failure was acknowledged; Sparkle's dismiss follows.
        case acknowledging
        /// Dismissed; the check waits for Sparkle's cycle to end,
        /// since a check started inside it only re-shows the offer.
        case waiting
        /// The fresh check is running.
        case checking
    }
    private(set) var retry: Retry = .none {
        didSet { updateCanCancel() }
    }

    /// The one question Sparkle waits on, the offer or the ready
    /// prompt; taken by its answer, so none is answered twice.
    private var reply: ((SPUUserUpdateChoice) -> Void)?
    private var cancellation: (() -> Void)? {
        didSet { updateCanCancel() }
    }
    /// Whether Cancel can still stop something: a download, or
    /// Try Again.
    @Published private(set) var canCancel = false
    /// Whether the installer already waits for KiwiDesk to quit.
    /// Not so for a download Sparkle kept because its installer
    /// still needs a password: Install starts that installer, and
    /// the ready prompt after it is already answered.
    private(set) var installsAtQuit: Bool
    private var installPressed = false
    /// Whether Download reads the feed again first: a parked offer
    /// is as old as its scheduled check, and a held one stops the
    /// later checks (#3139, #4305).
    var rechecksAtDownload = false
    /// Cancel was pressed while the retried check runs: Sparkle's
    /// next word ends the session whatever it is, since its own
    /// cancellation may be still to come or past working (#4305).
    private(set) var cancelRequested = false {
        didSet { updateCanCancel() }
    }
    private var acknowledgement: (() -> Void)?
    private var retryTermination: (() -> Void)?

    /// Starts the check a Try Again needs; set by the driver.
    var startCheck: () -> Void = {}
    /// Hides the window without ending the session.
    var hide: () -> Void = {}
    /// Closes the window: Later answered the offer.
    var end: () -> Void = {}
    /// Told once the phase moved to another `UpdateMenuStep`, a
    /// whole percent of the download included.
    var onStepChanged: () -> Void = {}
    /// The user pressed Install and the installer takes over — the
    /// one point a relaunch is coming, so the notes count as read
    /// and the relaunch narrates itself (#1667, #4305).
    var onInstalling: () -> Void = {}
    /// Try Again is about to re-send the quit. Sparkle announces its
    /// relaunch once, and a cancelled quit withdrew that (#4345).
    var onRetryQuit: () -> Void = {}
    /// Speaks a phase Sparkle moved to on its own — never one the
    /// user's own press caused.
    var announce: (UpdateWindowPhase) -> Void = { _ in }
    /// Arms the check that KiwiDesk quit after the installer
    /// asked it to: ten seconds, or by hand in a test.
    var armQuitWatch: (@escaping @MainActor () -> Void) -> Void = {
        fire in
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
            MainActor.assumeIsolated(fire)
        }
    }
    /// Only the latest armed watch may fail the install.
    private var quitWatch = 0

    init(
        reply: @escaping (SPUUserUpdateChoice) -> Void,
        stage: SPUUserUpdateStage = .notDownloaded
    ) {
        self.reply = reply
        phase = UpdateWindowPhase(opening: stage)
        installsAtQuit = stage == .installing
    }

    private func answer(_ choice: SPUUserUpdateChoice) {
        let reply = self.reply
        self.reply = nil
        reply?(choice)
    }

    private func updateCanCancel() {
        canCancel =
            !cancelRequested && (cancellation != nil || retry != .none)
    }

    // MARK: - Sparkle → session

    /// The fresh check found the update again: download it, or
    /// wait for Install where the installer already holds it.
    func refound(
        stage: SPUUserUpdateStage,
        reply: @escaping (SPUUserUpdateChoice) -> Void
    ) {
        retry = .none
        cancellation = nil
        installPressed = false
        switch stage {
        case .installing: return ready(reply: reply)
        case .downloaded: phase = .preparing
        default: phase = .downloading(received: 0, expected: nil)
        }
        reply(.install)
    }

    /// Try Again's fresh check started; Cancel stops it.
    func checkStarted(cancellation: @escaping () -> Void) {
        guard !cancelRequested else { return cancellation() }
        self.cancellation = cancellation
    }

    /// A broken delta falls back to a full download here, long
    /// after an Install press, so that press no longer counts.
    func downloadStarted(cancellation: @escaping () -> Void) {
        installPressed = false
        self.cancellation = cancellation
        phase = .downloading(received: 0, expected: nil)
    }

    func downloadExpects(_ length: UInt64) {
        guard case .downloading(let received, _) = phase else { return }
        phase = .downloading(
            received: received,
            expected: length > 0 ? length : nil
        )
    }

    func downloadReceived(_ length: UInt64) {
        guard case .downloading(let received, let expected) = phase
        else { return }
        phase = .downloading(
            received: received + length,
            expected: expected
        )
    }

    func preparing() {
        cancellation = nil
        phase = .preparing
        announce(phase)
    }

    /// Downloaded and prepared: Sparkle asks before it restarts
    /// KiwiDesk, and `reply` waits for the user's Install (#4305).
    func ready(reply: @escaping (SPUUserUpdateChoice) -> Void) {
        cancellation = nil
        self.reply = reply
        installsAtQuit = true
        guard !installPressed else { return startInstalling() }
        phase = .ready
        announce(phase)
    }

    private func startInstalling() {
        installPressed = false
        onInstalling()
        phase = .installing
        answer(.install)
    }

    /// The installer sent its quit, or the relaunch is under way.
    func installing(retryTermination: (() -> Void)?) {
        self.retryTermination = retryTermination
        phase = .installing
        announce(phase)
        if retryTermination != nil { watchQuit() }
    }

    private func watchQuit() {
        quitWatch += 1
        let armed = quitWatch
        armQuitWatch { [weak self] in
            guard let self, self.quitWatch == armed else { return }
            self.quitStalled()
        }
    }

    /// KiwiDesk is still running well after the installer asked
    /// it to quit.
    func quitStalled() {
        guard phase == .installing, retryTermination != nil
        else { return }
        phase = .failed(.quit)
        announce(phase)
    }

    /// The acknowledgement alone answers Sparkle: a ready prompt
    /// still held is dropped, since answering it too would abort
    /// the session twice and tear down Try Again (#4305).
    func failed(acknowledgement: @escaping () -> Void) {
        guard !cancelRequested else {
            retry = .none
            return acknowledgement()
        }
        self.acknowledgement = acknowledgement
        reply = nil
        installPressed = false
        cancellation = nil
        retry = .none
        phase = .failed(phase.pastDownload ? .install : .download)
        announce(phase)
    }

    /// Sparkle tore the session down. True when the window stays:
    /// only the dismiss a Try Again's acknowledgement causes.
    func dismissed() -> Bool {
        guard retry == .acknowledging else { return false }
        retry = .waiting
        return true
    }

    /// Sparkle's update cycle ended: Try Again's check may start.
    func cycleEnded() {
        guard retry == .waiting else { return }
        retry = .checking
        startCheck()
    }

    // MARK: - Buttons → Sparkle

    func download() {
        guard phase == .found else { return }
        phase = .downloading(received: 0, expected: nil)
        guard rechecksAtDownload else { return answer(.install) }
        // Try Again's road: the same build downloads unasked, a
        // newer one is offered instead.
        rechecksAtDownload = false
        retry = .acknowledging
        answer(.dismiss)
    }

    /// Install and Relaunch, the second press.
    func install() {
        guard phase == .ready else { return }
        guard installsAtQuit else {
            installPressed = true
            phase = .preparing
            return answer(.install)
        }
        startInstalling()
    }

    /// The Later button.
    func later() {
        switch phase {
        case .found:
            answer(.dismiss)
            end()
        case .failed(.download), .failed(.install):
            acknowledge()
        case .ready, .failed(.quit):
            // Sparkle's session stays, so the row opens this offer.
            hide()
        case .downloading, .preparing, .installing:
            break
        }
    }

    /// Escape, ⌘W or the close button: Later where the footer
    /// offers it, else the window goes and the work goes on.
    func close() {
        switch phase {
        case .found, .ready, .failed: later()
        case .downloading, .preparing: hide()
        case .installing: break
        }
    }

    /// Stops the download, or a Try Again at whichever point its
    /// check has reached.
    func cancel() {
        guard case .downloading = phase else { return }
        let cancellation = self.cancellation
        self.cancellation = nil
        if retry == .checking {
            cancelRequested = true
            hide()
        }
        if let cancellation { return cancellation() }
        switch retry {
        case .none, .checking: break
        case .acknowledging: retry = .none
        case .waiting: end()
        }
    }

    func tryAgain() {
        switch phase {
        case .failed(.download), .failed(.install):
            retry = .acknowledging
            phase = .downloading(received: 0, expected: nil)
            acknowledge()
        case .failed(.quit):
            phase = .installing
            onRetryQuit()
            retryTermination?()
            watchQuit()
        default:
            break
        }
    }

    /// The step's prominent button, for a surface that hears Return
    /// itself; nothing where the step has none.
    func pressPrimary() {
        switch phase {
        case .found: download()
        case .ready: install()
        case .failed: tryAgain()
        case .downloading, .preparing, .installing: break
        }
    }

    private func acknowledge() {
        let acknowledgement = self.acknowledgement
        self.acknowledgement = nil
        acknowledgement?()
    }
}
