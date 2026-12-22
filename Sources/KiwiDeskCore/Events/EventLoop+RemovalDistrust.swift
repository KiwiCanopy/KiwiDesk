import ApplicationServices
import Foundation

/// One #1157 continuous-absence episode, opened by its first
/// refusal and ended by the re-list or the registration release.
struct RemovalEpisode {
    /// Follow-up arms spent against `removalRecheckCap`.
    var arms = 0
    /// When the first refusal opened it, on `EventLoop.wallClock`.
    var opened: Date = .distantPast
    /// The expected-absence arm that opened it; nil for a census
    /// refusal — a close the distrust is delaying (#2002).
    var cause: EventLoop.ExpectedAbsence?
}

/// The removal-distrust gate (#1157): a sweep close candidate
/// the on-screen census still shows is refused, because the
/// census may REFUSE a removal, never cause one. The argument —
/// the #913 mirror, the asymmetry, the accepted residue — is
/// accessibility-removals.md's.
extension EventLoop {
    /// Fresh one-shot arms one episode may spend. Every counted
    /// arm is a full-delay pass — a refusal that rides an
    /// already-armed one-shot queues without spending — and past
    /// the cap the episode goes quiet rather than polling a
    /// permanently mismatched app (#1157). The expected-absence
    /// arms (#1145, #1215, #1272) spend the SAME arms
    /// census-blind, so their budget is two
    /// `KiwiCore.timings.transientRetrackDelay` passes: ~1.5 s, past the
    /// ~1 s switch transition measured on device (2026-09-01,
    /// macOS 26.6.2) in which a carried window is on no reading,
    /// past the ~0.5 s a fullscreen transition orders a window
    /// out (Zen, 2026-09-05), and past the 30–130 ms by which a
    /// gesture switch's destroys precede its handler (2026-09-21).
    static let removalRecheckCap = 2

    /// How long hosted nowhere reads as a fullscreen transition.
    /// Past the 400–510 ms an entry holds it (device, 2026-11-06)
    /// and under the first recheck's delay, so that recheck ends a
    /// close (#2935).
    static let hostedNowhereBeat: TimeInterval = 0.7

    /// Why a vanished window is EXPECTED absent for a beat: the
    /// sticky carry has it in flight (#1145), the carry OWES it a
    /// move it has not made yet (#1215), or a native fullscreen
    /// transition has it ordered out (#1272). All three spend the
    /// one episode ledger; the case names the log line.
    enum ExpectedAbsence {
        case carried
        case awaitingCarry
        case fullscreen
    }

    /// Refuses one sweep removal for a window the census still
    /// shows, or one an arm expects absent (`blind`). The first
    /// refusal of a continuous-absence episode logs; a refusal
    /// queues a follow-up reconcile while the episode has arms
    /// left (`removalRecheckCap`), so a TRUE close still
    /// compositing at sweep time converges on the recheck
    /// one-shot instead of waiting for the next incidental pass.
    /// `armed` is the arm open beside a census refusal: it names
    /// the episode's cause without the blind log line.
    func refuseRemoval(
        _ id: WindowID,
        pid: pid_t,
        app: AppRef,
        blind: ExpectedAbsence? = nil,
        armed: ExpectedAbsence? = nil
    ) {
        let spent = removalDistrusted[id]?.arms
        if spent == nil {
            removalDistrusted[id] = RemovalEpisode(
                opened: wallClock(),
                cause: blind ?? armed
            )
            let cause: String
            switch blind {
            case .carried:
                cause = "carried across Desktops (#1145)"
            case .awaitingCarry:
                cause = "awaiting the Desktop-reach carry (#1215)"
            case .fullscreen:
                cause = "in a native fullscreen transition (#1272)"
            case nil:
                cause = "still on screen"
            }
            onLog(
                "close distrust: w\(id.raw) of "
                    + "\(app.bundleID ?? app.name) missing from "
                    + "the AX list but \(cause) — removal refused"
            )
        }
        let arms = spent ?? 0
        guard arms < Self.removalRecheckCap else { return }
        if queueRemovalRecheck(pid: pid) {
            removalDistrusted[id]?.arms = arms + 1
        }
    }

    /// Owes `pid` one more reconcile on the recheck one-shot — a
    /// refused removal's, and the second reading a tracked window's
    /// first ignored one owes (#4082). True where this ask armed it.
    @discardableResult
    func queueRemovalRecheck(pid: pid_t) -> Bool {
        let wasIdle = pendingRemovalRecheck.isEmpty
        pendingRemovalRecheck.insert(pid)
        if wasIdle { onRemovalDistrust() }
        return wasIdle
    }

    /// The expected-absence arms (#1145, #1215, #1272). A window an arm
    /// expects present is refused outright while the census shows
    /// it (#1157's own rule), and census-blind while the ONE
    /// episode ledger still has arms (`removalRecheckCap`), so
    /// every blind refusal is followed by the recheck that can
    /// end it. State AND registration are kept, so the reconcile
    /// that lists the window again re-elements the same id rather
    /// than re-creating it. False outside every arm and past the
    /// cap: a genuine close (accessibility-removals.md).
    func refusesExpectedRemoval(
        _ id: WindowID,
        pid: pid_t,
        app: AppRef,
        census: () -> Set<WindowID>
    ) -> Bool {
        guard let arm = expectedAbsence(of: id) else { return false }
        if census().contains(id) {
            refuseRemoval(id, pid: pid, app: app, armed: arm)
            return true
        }
        guard (removalDistrusted[id]?.arms ?? 0) < Self.removalRecheckCap
        else { return false }
        refuseRemoval(id, pid: pid, app: app, blind: arm)
        return true
    }

    /// Which arm, if any, expects `id` present now — the one
    /// reading the sweep and the destroy notification's deferral
    /// share. Never the switch grace: a slow app's element dies
    /// well after it (device, 2026-09-02), a fullscreen exit's
    /// sweep can run inside it, and a switch alone says nothing
    /// about a window nobody moved.
    func expectedAbsence(of id: WindowID) -> ExpectedAbsence? {
        if carriedRemovalArmIsOpen(for: id) { return .carried }
        if reachDepartureArmIsOpen(for: id) { return .awaitingCarry }
        if fullscreenRemovalArmIsOpen(for: id) { return .fullscreen }
        return nil
    }

    /// The carried arm (#1145): the carry has this window IN
    /// FLIGHT — moved within `KiwiCore.inFlightWindow`, the seam's
    /// own reading.
    func carriedRemovalArmIsOpen(for id: WindowID) -> Bool {
        carriedWindows().contains(id)
    }

    /// The reach-departure arm (#1215): the carry OWES this
    /// window a move it has not made yet — its element died on a
    /// gesture switch ahead of the handler — read through the one
    /// `reachAwaitsCarry` seam, which may only ever REFUSE
    /// (accessibility-removals.md).
    func reachDepartureArmIsOpen(for id: WindowID) -> Bool {
        reachAwaitsCarry(id)
    }

    /// The fullscreen arm (#1272, accessibility-removals.md): EXIT is read
    /// off the loop's own last reading (`detectedFullscreen`),
    /// ENTER off the compositor's word through
    /// `fullscreenSpaceHosts`. "Still hosted" alone is never the
    /// signal — a closed window lingers on its Desktop's Space —
    /// so only the fullscreen half tells the transition from a
    /// close. The transition's first beat hosts it on NO Space
    /// (#2935), which is believed only for
    /// `hostedNowhereBeat` from the episode's opening, since a
    /// close ends there too. Nowhere reads first: a read that
    /// sees the hand-off to the fullscreen Space answers either
    /// way.
    func fullscreenRemovalArmIsOpen(for id: WindowID) -> Bool {
        if detectedFullscreen[id] == true { return true }
        if hostedNowhereIsBelieved(id), compositorHostsNowhere(id) {
            return true
        }
        return fullscreenSpaceHosts(id)
    }

    private func hostedNowhereIsBelieved(_ id: WindowID) -> Bool {
        guard let opened = removalDistrusted[id]?.opened else {
            return true
        }
        return wallClock().timeIntervalSince(opened)
            < Self.hostedNowhereBeat
    }

    /// When the episode a CENSUS refusal opened on `id` began — a
    /// close the distrust is delaying — nil for no episode or one
    /// an expected-absence arm opened: the #2002 debt's one
    /// reading of the machine, judged on the cause recorded at
    /// the opening rather than the arms' state now.
    func delayedCloseOpened(_ id: WindowID) -> Date? {
        guard let episode = removalDistrusted[id], episode.cause == nil
        else { return nil }
        return episode.opened
    }

    /// A window back in the AX list ends its episode (#1157), so
    /// a later absence is refused — and logged — afresh; the core
    /// hears which ended without a close (#2002).
    func endRemovalEpisodes(relisted live: Set<WindowID>) {
        let ended = Set(removalDistrusted.keys).intersection(live)
        guard !ended.isEmpty else { return }
        removalDistrusted = removalDistrusted.filter {
            !ended.contains($0.key)
        }
        onRemovalEpisodesEnded(ended)
    }

    /// Hands the pids owed a distrust follow-up to the scheduled
    /// task and clears the queue (#1157).
    func drainPendingRemovalRecheck() -> Set<pid_t> {
        let pids = pendingRemovalRecheck
        pendingRemovalRecheck = []
        return pids
    }
}
