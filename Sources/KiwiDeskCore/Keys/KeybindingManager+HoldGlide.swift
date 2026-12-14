import Foundation

/// Keybinding hold-to-glide integration and event routing (#1056, #1082).
extension KeybindingManager {
    /// Whether a held glide is applying right now.
    public var isGliding: Bool { holdGlide.isGliding }

    /// Whether a glide frame's own write is executing right now.
    public var isApplyingGlideStep: Bool {
        holdGlide.isApplyingGlideStep
    }

    /// Connects release event channel to `HoldGlide`
    /// (`HoldGlideEligibilitySeamTests`).
    func wireHoldGlideChannels(registrar: HotkeyRegistrar) {
        if let reporting =
            registrar as? HotkeyReleaseReporting
        {
            holdGlide.releaseCapable = true
            reporting.onRelease = { [weak self] id in
                self?.routeRelease(id: id)
            }
        }
        holdGlide.onOverrun = { [weak self] in
            self?.onLog(
                "hold-glide: run exceeded its bound and was "
                    + "force-ended (release event lost?)"
            )
        }
    }

    /// Records command executed during hotkey press for glide eligibility.
    public func noteCommand(
        _ name: String,
        args: [JSONValue],
        succeeded: Bool
    ) {
        guard isFiring else { return }
        holdGlide.noteCommand(
            name,
            args: args,
            succeeded: succeeded
        )
    }

    /// Notifies the glide of a size-limit refusal cue (#933) —
    /// heard during the press fire AND during the glide, which
    /// runs outside any fire. Stated residue (code review,
    /// 2026-08-29): the same `cueResizeRefusal` funnel serves the
    /// MOUSE end, so a mouse refusal during a glide ends the
    /// keyboard hold. Accepted — it needs a drag and a held chord
    /// at once, and the failure is a hold that stops early. The
    /// armed term widens that residue to the key-repeat wait, and to
    /// a CLI refusal, on the same terms.
    public func noteResizeRefusal() {
        // An armed hold too: a write's report lands in the key-repeat
        // wait (#2994).
        guard isFiring || holdGlide.isGliding || holdGlide.heldID != nil
        else { return }
        holdGlide.noteRefusal()
    }

    /// Ends a running glide with no cue: where a hold stops short of
    /// a push, which is no refusal (#2709).
    public func endGlide() {
        guard holdGlide.isGliding else { return }
        holdGlide.cancelRun()
    }

    /// Executes the key-down binding, then lets the ladder judge
    /// the fire's tally (#1056/#1082). `id` is CARRIED from the
    /// registration itself, and looked up for EXISTENCE only — the
    /// one question the table still answers honestly after a Lua
    /// body rebuilds the bindings: `bind` inside a body runs
    /// `deactivate`, minting fresh ids, so the release for THIS
    /// press's id will never arrive and a glide armed on it would
    /// run to `maxRunSeconds`. The glide re-issues the captured
    /// command and never looks anything up, so the question must
    /// be asked here — never re-deriving WHICH binding to act on.
    func pressFire(ref: Int32, combo: KeyCombo, id: UInt32?) {
        firePress(id: id, label: "key \(combo)") {
            fire(ref: ref, combo: combo)
        }
    }

    /// A press's fire scope for the hold engine: the press stamped,
    /// the tally begun, `run`, then the glide armed for a Carbon `id`
    /// that survived it, else cancelled — a tap reports no release.
    /// The stamp precedes `run`, so a placement the binding makes is
    /// newer than its press and a self-focus after it is still
    /// bounced (#3919); `execute` (Lua timers, IPC) never stamps.
    func firePress(id: UInt32?, label: String, _ run: () -> Void) {
        keyPressStamp.note(pressClock())
        let outer = holdGlide.beginFire()
        fireScope(label, run)
        if let id, activeBindings[id] != nil {
            holdGlide.endFire(id: id)
        } else {
            holdGlide.cancelRun()
        }
        holdGlide.restoreTally(outer)
    }
}
