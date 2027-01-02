import AppKit
import ApplicationServices

/// The automatic float verdict (#1810): the force-float reason
/// first, else detection over one window's `WindowFacts` (#1883).
extension EventLoop {
    /// Where detection's half of a verdict comes from: facts
    /// already read, or what an off-main read found (#1933).
    enum FloatDetectionSource {
        case facts(WindowFacts)
        case read(AutoFloatReason?)
    }

    /// The automatic verdict for one tracked window (#1810) — the
    /// one composition `track` and `recheckFloat` both take — and
    /// the one place `guessedApps` learns an app (#2071).
    func autoFloatVerdict(
        _ source: FloatDetectionSource,
        id: WindowID,
        pid: pid_t,
        app: AppRef
    ) -> FloatVerdict {
        let verdict = Self.composeVerdict(
            source,
            pid: pid,
            activationPolicy: policy(of: pid),
            tilesAsOwnWindow: tilesAsOwnWindow(pid: pid, id: id),
            app: app.listKey,
            rules: floatRules
        )
        let forced = forceFloatReason(pid: pid, id: id)
        noteGuess(verdict, forced: forced, pid: pid, app: app)
        return verdict
    }

    /// Files the app where the guess floats the window, or would
    /// were it not escaped: no Dock icon is read whatever the
    /// rules; a fixed size only where the guess asked (#2071).
    private func noteGuess(
        _ verdict: FloatVerdict,
        forced: AutoFloatReason?,
        pid: pid_t,
        app: AppRef
    ) {
        guard let key = app.listKey,
            forced?.isGuess == true
                || verdict.reason?.isGuess == true
        else { return }
        guessedApps.note(bundleID: key, name: app.name)
    }

    /// Owes every tracked window of an app whose guess changed from
    /// `old` a judgement as at adoption, a fixed size's included
    /// (#2173). Its verdict stands until a read answers, so nobody
    /// asking in between hears that nothing floats the window.
    func rejudgeGuesses(from old: FloatGuess) {
        for (pid, windows) in elements {
            let app = appRef(of: pid).listKey
            guard
                old.applies(toApp: app)
                    != floatRules.guess.applies(toApp: app)
            else { continue }
            rejudged.formUnion(windows.keys)
        }
    }

    /// `rejudgeGuesses` for windows a list adopted after a callback
    /// changed the guess from `old`, by the old one: those tiled or
    /// floated by a rule, whose verdict refuses a later fixed size. A
    /// raised one would tile on a forgotten verdict (#2572).
    func oweAdoptions(
        _ ids: [WindowID],
        of app: AppRef,
        from old: FloatGuess
    ) {
        guard
            old.applies(toApp: app.listKey)
                != floatRules.guess.applies(toApp: app.listKey)
        else { return }
        rejudged.formUnion(
            ids.filter {
                let verdict = detectedFloating[$0]
                return verdict == .tiles || verdict == .floats(.rule)
            }
        )
    }

    /// A transient overlay floats for a *structural* reason — a
    /// dialog, panel or raised layer, or a Dock-less app while a
    /// guess may float it (#2173) — never because a float rule
    /// matched, so a user-floated standard window keeps its ring
    /// while a launcher does not (#300). For a foreign window the
    /// verdict's reason says it; an own window has no such reason
    /// (#315, see `classifiesAsOverlay`), so its structure does.
    nonisolated static func isOverlay(
        _ verdict: FloatVerdict,
        ownProcess: Bool,
        structural: Bool
    ) -> Bool {
        guard !ownProcess else { return structural }
        switch verdict.reason {
        case .panel, .raisedLayer, .accessoryApp: return true
        case .rule, .fixedSize, .pocket, nil: return false
        }
    }

    /// `autoFloatVerdict` over the app's policy and the own-window
    /// mark as read, pure where the source is: a forced float asks
    /// detection nothing (#1883 replays dumps through it).
    nonisolated static func composeVerdict(
        _ source: FloatDetectionSource,
        pid: pid_t,
        activationPolicy: NSApplication.ActivationPolicy,
        tilesAsOwnWindow: Bool,
        app: String?,
        rules: FloatRules
    ) -> FloatVerdict {
        if let forced = forceFloatReason(
            pid: pid,
            activationPolicy: activationPolicy,
            tilesAsOwnWindow: tilesAsOwnWindow
        ), forced != .accessoryApp || rules.guess.applies(toApp: app) {
            return .floats(forced)
        }
        let facts: WindowFacts
        switch source {
        case .facts(let read):
            facts = read
        case .read(let reason):
            return FloatVerdict(reason)
        }
        return FloatVerdict(
            FloatDetection.autoFloatReason(
                facts,
                app: app,
                rules: rules
            )
        )
    }
}
