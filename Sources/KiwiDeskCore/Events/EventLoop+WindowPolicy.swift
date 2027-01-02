import AppKit
import ApplicationServices

/// Window/app classification shared by attachment, tracking, and
/// reconcile. Keeping it here prevents those funnels drifting.
extension EventLoop {
    nonisolated static func isOwnProcess(_ pid: pid_t) -> Bool {
        pid == getpid()
    }

    /// Regular and accessory apps are observed from launch.
    /// Accessory observation must begin while the app is still
    /// windowless: its first standard window may appear without a
    /// later activation notification (#177).
    nonisolated static func shouldAttach(
        pid: pid_t,
        activationPolicy: NSApplication.ActivationPolicy,
        isIgnored: Bool
    ) -> Bool {
        guard !isIgnored else { return false }
        // Observe self before Settings exists, so its eventual
        // AXWindowCreated notification cannot depend on an app-
        // activation notification being delivered.
        if isOwnProcess(pid) { return true }
        return switch activationPolicy {
        case .regular, .accessory:
            true
        case .prohibited:
            false
        @unknown default:
            false
        }
    }

    /// Complete ownership gate for an already-delivered callback or
    /// reconcile. Requiring the observer prevents a callback queued
    /// before detach from recreating state; re-reading policy closes
    /// the interval before the next workspace lifecycle notification.
    nonisolated static func ownsObservation(
        hasObserver: Bool,
        pid: pid_t,
        activationPolicy: NSApplication.ActivationPolicy,
        isIgnored: Bool
    ) -> Bool {
        hasObserver
            && shouldAttach(
                pid: pid,
                activationPolicy: activationPolicy,
                isIgnored: isIgnored
            )
    }

    /// Standard windows from accessory/menu-bar apps are real
    /// managed windows, but float by default: their utility UI
    /// should never be absorbed into a desktop layout.
    ///
    /// Own windows discriminate per WINDOW, never per process
    /// (#678 item 18): a window marked with
    /// `OwnWindowTiling.identifier` tiles like any other, and
    /// every other own window is chrome and stays force-floated.
    /// That type's doc carries the argument and the census of
    /// which own window is which — do not re-list them here.
    nonisolated static func shouldForceFloat(
        pid: pid_t,
        activationPolicy: NSApplication.ActivationPolicy,
        tilesAsOwnWindow: Bool
    ) -> Bool {
        if isOwnProcess(pid) { return !tilesAsOwnWindow }
        return floatsAsAccessory(activationPolicy)
    }

    /// The third-party clause, named once and shared by the two
    /// predicates that need it. `shouldForceFloat` and
    /// `classifiesAsOverlay` answer disjoint domains — own
    /// windows vs everyone else — so neither is expressible as
    /// the other with an argument pinned, and pinning one was
    /// how a parameter came to be passed into a branch that
    /// could not reach it.
    nonisolated static func floatsAsAccessory(
        _ activationPolicy: NSApplication.ActivationPolicy
    ) -> Bool {
        activationPolicy == .accessory
    }

    /// The live force-float verdict for one tracked window. The
    /// own-window arm reads the tiling mark through
    /// `ownWindowIdentifier`, which is the injected seam — so a
    /// test proves BOTH arms without a real `NSWindow`, and a
    /// call site that stops consulting it reds
    /// (`SelfWindowExclusionTests`, the flag being otherwise
    /// unobservable from outside).
    func shouldForceFloat(pid: pid_t, id: WindowID) -> Bool {
        forceFloatReason(pid: pid, id: id) != nil
    }

    /// `shouldForceFloat` as a reason (#1810): own chrome reads as
    /// a panel, anyone else's as an app with no Dock icon.
    nonisolated static func forceFloatReason(
        pid: pid_t,
        activationPolicy: NSApplication.ActivationPolicy,
        tilesAsOwnWindow: Bool
    ) -> AutoFloatReason? {
        guard
            shouldForceFloat(
                pid: pid,
                activationPolicy: activationPolicy,
                tilesAsOwnWindow: tilesAsOwnWindow
            )
        else { return nil }
        return isOwnProcess(pid) ? .panel : .accessoryApp
    }

    /// The live force-float reason for one tracked window — the
    /// static above over the app's live policy and the mark.
    func forceFloatReason(pid: pid_t, id: WindowID) -> AutoFloatReason? {
        Self.forceFloatReason(
            pid: pid,
            activationPolicy: policy(of: pid),
            tilesAsOwnWindow: tilesAsOwnWindow(pid: pid, id: id)
        )
    }

    /// Whether `id` is the own window that tiles, read through the
    /// `ownWindowIdentifier` seam.
    func tilesAsOwnWindow(pid: pid_t, id: WindowID) -> Bool {
        Self.isOwnProcess(pid)
            && ownWindowIdentifier(id) == OwnWindowTiling.identifier
    }

    /// Maps an own window id to its `NSWindow` — the one place
    /// AX identity meets AppKit identity, shared by the ignore
    /// gate (`canBecomeMain`) and by `ownWindowIdentifier`'s
    /// production default (the tiling mark).
    public static func ownWindow(number: Int) -> NSWindow? {
        NSApplication.shared.windows.first { $0.windowNumber == number }
    }

    /// An own window that does not tile — every own window but
    /// the marked one: the bars, the rings, the panels (#1937).
    static func isOwnChrome(number: Int) -> Bool {
        ownWindow(number: number)?.identifier?.rawValue
            != OwnWindowTiling.identifier
    }

    /// The inverse, for a GUI handing Core one of its own
    /// windows (#1281): nil where AppKit reports no window
    /// device, which it does as a number `<= 0`.
    static func ownWindowID(number: Int) -> WindowID? {
        guard number > 0, let raw = UInt32(exactly: number) else {
            return nil
        }
        return WindowID(raw)
    }

    /// The *structural* half of the transient-overlay
    /// classification (#300): third-party accessory-app windows
    /// — but never our own (#315). Any own window that reaches
    /// tracking is main-capable by construction
    /// (`shouldIgnoreOwnWindow` dropped every own panel — ghost,
    /// drop zone, border ring — before classification), so the
    /// own-process half of `shouldForceFloat` must not sweep an
    /// own window into the launcher class: a marked own window
    /// tiles outright (#678 item 18) and force-floated own
    /// chrome keeps its focus ring. Third-party accessory apps
    /// stay swept — their windows are menu-bar utility UI, the
    /// #300 case.
    ///
    /// Load-bearing since #448: the hard ignore gate
    /// (`FloatDetection.shouldIgnore`'s `isAccessory` arm) also
    /// keys on this predicate. It must stay exactly
    /// "third-party accessory activation policy" — widening it
    /// toward the fuller transient-overlay definition (panel
    /// subroles, raised layers) would silently widen the ignore
    /// gate to regular apps' panels, which must only float. Their
    /// one exception, a raised system dialog (#4082), is that
    /// gate's own arm.
    nonisolated static func classifiesAsOverlay(
        pid: pid_t,
        activationPolicy: NSApplication.ActivationPolicy
    ) -> Bool {
        !isOwnProcess(pid)
            && floatsAsAccessory(activationPolicy)
    }

    func classifiesAsOverlay(pid: pid_t) -> Bool {
        Self.classifiesAsOverlay(
            pid: pid,
            activationPolicy: policy(of: pid)
        )
    }

    /// App-wide hard gate shared by attachment, queued AX
    /// callbacks, and reconcile. Built-in system overlays use
    /// the same no-observer path as user `ignore_rules`.
    func shouldIgnoreApp(_ app: AppRef) -> Bool {
        ignoreRules.matches(app: app.listKey)
            || FloatDetection.isBuiltInIgnoredApp(
                bundleID: app.bundleID
            )
    }

    /// Whether a boot pass queues this app at all. Faceless
    /// (`.prohibited`) helpers and ignore-listed apps can never
    /// attach, so a queued step for one is inert — and on a
    /// heavy session they are most of the process table, which
    /// made the count the menu narrates read "apps: 3 of 145"
    /// over a desk showing five: the total is the queue, and
    /// the queue was every running process. Filtering at queue
    /// build keeps the narrated total the real workload;
    /// `attach`'s own `shouldAttach` guard stays, because every
    /// non-boot caller still needs it.
    ///
    /// An app already holding an observer is always admitted:
    /// the startup sweep is the pass the deferred window-rule
    /// re-check rides (`BootWindowRuleReconcileTests`), so its
    /// `syncObservation` must still reach an attached app whose
    /// fresh rules now say ignore — that visit IS the detach.
    /// This is policy, not the #1037 WindowServer census: an
    /// admitted app that shows nothing is still visited, which
    /// is the #662 warm the sweep exists to pay.
    ///
    /// The scan asks the census beside this and leaves an app
    /// without a window to the sweep; the census can never JOIN
    /// this predicate, which the sweep asks too: a
    /// windowless agent's observer is the only channel that
    /// reports its first window (#177), because the
    /// WindowServer announces apps and Mission Control to a
    /// foreign connection, never windows — probed 2026-08-27
    /// on macOS 26.6.2, record and codes on #890 — so a
    /// census-widened admission hands first windows to the
    /// scheduled heal's latency.
    func bootPassAdmits(_ app: RunningApp) -> Bool {
        observers[app.pid] != nil
            || Self.shouldAttach(
                pid: app.pid,
                activationPolicy: app.activationPolicy,
                isIgnored: shouldIgnoreApp(app.ref)
            )
    }

    /// KiwiDesk's normal Settings window can become a main app
    /// window. Its internal overlay panels cannot, giving one
    /// robust distinction for drag/drop, App Bar, and border
    /// overlays. Titled dialogs and alerts (e.g. Sparkle update
    /// alerts) that can become key are managed as floating chrome;
    /// borderless utility panels and hidden windows stay ignored.
    nonisolated static func shouldIgnoreOwnWindow(
        pid: pid_t,
        canBecomeMain: Bool,
        canBecomeKey: Bool = false,
        isTitled: Bool = false,
        isVisible: Bool = true
    ) -> Bool {
        guard isOwnProcess(pid) else { return false }
        guard isVisible else { return true }
        let isManaged = canBecomeMain || (canBecomeKey && isTitled)
        return !isManaged
    }

    /// `id` is the window's, where the caller already read it
    /// (#1933); nil asks the element. `titlebarButton` likewise:
    /// the off-main list read carries it for a raised-layer
    /// window, and nil reads it here where the #2072 escape needs it;
    /// `subrole` likewise, read live only for a raised window.
    /// `tracked` judges a window already in state below the
    /// screen-saver level (#2069).
    func shouldIgnore(
        _ element: AXUIElement,
        id known: WindowID? = nil,
        pid: pid_t,
        app: AppRef,
        layer: Int? = nil,
        isAccessory: Bool,
        tracked: Bool,
        subrole: String? = nil,
        titlebarButton: Bool? = nil
    ) -> Bool {
        if Self.isOwnProcess(pid) {
            guard
                let window = (known ?? AXHelper.windowID(of: element))
                    .flatMap({ Self.ownWindow(number: Int($0.raw)) })
            else {
                return true
            }
            return Self.shouldIgnoreOwnWindow(
                pid: pid,
                canBecomeMain: window.canBecomeMain,
                canBecomeKey: window.canBecomeKey,
                isTitled: window.styleMask.contains(.titled),
                isVisible: window.isVisible
            )
        }
        if shouldIgnoreApp(app) {
            return true
        }
        guard let id = known ?? AXHelper.windowID(of: element) else {
            return false
        }
        let resolved = FloatDetection.judgedLayer(
            layer ?? FloatDetection.windowLayer(of: id) ?? 0,
            tracked: tracked
        )
        let dialog = FloatDetection.isRaisedSystemDialog(
            layer: resolved,
            subrole: subrole ?? AXHelper.subrole(of: element)
        )
        let button =
            FloatDetection.needsTitlebarButton(
                layer: resolved,
                isAccessory: isAccessory,
                bundleID: app.bundleID,
                systemDialog: dialog
            )
            ? titlebarButton ?? Self.readsTitlebarButton(element, id: id)
            : false
        return FloatDetection.shouldIgnore(
            app: app,
            layer: resolved,
            isAccessory: isAccessory,
            rules: ignoreRules,
            systemDialog: dialog,
            titlebarButton: button
        )
    }

    /// The title-bar button where no list read carried it: `track`,
    /// a sync reconcile, an untracked focus report. An unanswered
    /// read is no button, so the window stays ignored.
    static func readsTitlebarButton(
        _ element: AXUIElement,
        id: WindowID
    ) -> Bool {
        AXHelper.windowTraits(element, id: id)?.hasTitlebarButton == true
    }

    /// The ids the ignore gate admitted for `pid` — what the
    /// visible-panel distrust leaves out.
    func admittedWindows(of pid: pid_t) -> Set<WindowID> {
        Set(elements[pid]?.keys ?? [:].keys)
    }
}
