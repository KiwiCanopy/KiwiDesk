import Foundation

/// The New Screen Setup window's Core half (#3648): when a screen
/// report finds a setup no profile holds and no default answers,
/// the profile last used with that many screens, else the one
/// running now, else the Standard runs for the session with its
/// arrangement (#3644), claiming and recording nothing, and the GUI
/// is asked. Use, Copy… and New Profile… are the deliberate
/// acts that store the answer.
extension KiwiCore {
    /// The profile choice of a change in the connected screens,
    /// asking where `announcing` — the first screen report and a
    /// settled count change. A same-count re-report (a wake, a
    /// resolution change) passes false, and the re-choice after a
    /// profile edit, a delete or a restore calls
    /// `handleMonitorChange` itself: no screen arrived, so none
    /// asks. Every call is a screen report, never an in-between one,
    /// so a default it loads takes the setup.
    func handleScreenChange(announcing: Bool) {
        let ask = carryingSyncAtBoot {  // #4611
            handleMonitorChange(storingDefault: true)
        }
        onNewScreenSetup(ask, announcing)
        drawForConnectedScreens()  // #3925
    }

    /// Runs `profile` on a setup it does not hold, for the session:
    /// a count's default, the suggestion an unheld setup gets, or a
    /// binding's pick. Numbered by `screenOrder(holding:)`; dirty,
    /// since the #36 fit is not exact. No claim, no record.
    func runOnUnheldSetup(_ profile: Profile, logging what: String) {
        if profile.name != profiles.currentName {
            apply(profile: profile, cause: .monitorChange)
            onLog("monitor change: loaded \(what) '\(profile.name)' (dirty)")
        } else {
            spacePins = keepingPins(
                of: Set(liveTemporarySpaces),
                over: runtimePins(of: profile)
            )
            returnHeldSpacesWithoutApply(to: profile)
        }
        profiles.markDirty()
    }

    /// Whether a change no profile answers asks at all — only on a
    /// desk with a profile of the user's own (#3644 ▸ newcomers
    /// ruling 1) — and the preselection it runs meanwhile. The one
    /// gate `handleMonitorChange` and the verdict both read.
    func askedPreselection(
        count: Int
    ) -> (
        asks: Bool,
        pick: (profile: Profile, why: String, lastUsed: Bool)?
    ) {
        guard profiles.hasOwnProfile else { return (false, nil) }
        return (true, preselectedProfile(count: count))
    }

    /// The New Screen Setup window's preselection short of the
    /// Standard: last used with `count` screens, else the profile
    /// running now, unless it is the starter desk. `lastUsed` says
    /// which rung answered, for the verdict's sentence.
    func preselectedProfile(
        count: Int
    ) -> (profile: Profile, why: String, lastUsed: Bool)? {
        if let last = profiles.lastProfile(count: count) {
            return (last, "last used profile", true)
        }
        guard let active = profiles.active, !active.isStarterSetup,
            let running = try? profiles.read(name: active.name)
        else { return nil }
        return (running, "running profile", false)
    }

    /// The ask a binding's load owes (#3648 ▸ Sitting A rulings 2
    /// and 3): only where the bound profile holds no setup for these
    /// screens and no other profile holds them either.
    func boundAsk(
        _ profile: Profile,
        desktop: Int,
        fingerprints: [String]
    ) -> NewScreenSetup? {
        guard profile.set(matching: fingerprints) == nil,
            !isOwnedElsewhere(fingerprints, than: profile.name),
            profiles.hasOwnProfile  // #3644 ▸ newcomers ruling 1
        else { return nil }
        return NewScreenSetup(
            screenCount: fingerprints.count,
            suggested: profile.name,
            boundDesktop: desktop,
            fingerprints: fingerprints
        )
    }

    /// Refuses an order that is not the connected screens'.
    func checkNewScreensOrder(_ order: ScreenOrder) throws {
        let live = liveFingerprints
        guard !live.isEmpty, order.fingerprints.count == live.count,
            MonitorSet(monitors: order.fingerprints).matches(live)
        else { throw NewScreenSetupRefusal.screensChanged }
    }

    private static func byName(_ names: [String]) -> [String] {
        names.sorted {
            $0.localizedStandardCompare($1) == .orderedAscending
        }
    }

    /// The profiles the window offers for the connected screens:
    /// every profile, by name (#3644 ▸ per-count default ruling 3).
    public func newScreenSetupProfiles() -> [String] {
        Self.byName(profiles.allProfiles().map(\.name))
    }

    /// The order `name` numbers the connected screens in, nil
    /// naming the Standard's left to right.
    public func newScreenSetupOrder(for name: String?) -> ScreenOrder {
        guard let name, let profile = try? profiles.read(name: name)
        else { return .leftToRight(state.workspaces.allDisplays) }
        return screenOrder(for: profile)
    }

    /// Copy…: a new profile that starts as `source`, named from
    /// `requested`, then Use on these screens in `order` with
    /// `arrangement`, nil for the source's own (#3644 ▸ previews
    /// ruling 4). Returns the name the copy took.
    @discardableResult
    public func copyForNewScreens(
        of source: String,
        named requested: String,
        order: ScreenOrder,
        arrangement: [SpaceID: ScreenSlotKey]? = nil,
        alwaysUse: Bool
    ) throws -> String {
        try checkNewScreensOrder(order)
        var copy = try profiles.read(name: source)
        // Before the write: a refused copy leaves no file (#3992).
        if let arrangement {
            try checkArrangement(arrangement, of: copy, in: order)
        }
        let name = try writeCopy(&copy, requested: requested)
        // A copy places its Spaces at any count (#3644 ▸ ruling
        // 2026-12-03), so it stores past Use's refusal.
        try storeForNewScreens(
            copy,
            order: order,
            arrangement: arrangement ?? self.arrangement(of: copy, in: order),
            alwaysUse: alwaysUse
        )
        return name
    }

    /// New Profile…: a new profile from the Standard composed for
    /// these screens, named from `requested`, then Use in `order`.
    /// Returns the name it took.
    @discardableResult
    public func newProfileForNewScreens(
        named requested: String,
        order: ScreenOrder,
        alwaysUse: Bool
    ) throws -> String {
        try checkNewScreensOrder(order)
        let displays = state.workspaces.allDisplays
        guard let composed = composeMonitorChangeFallback(displays: displays)
        else { throw NewScreenSetupRefusal.noStandard }
        apply(composed: composed, forceRetile: false)
        let name = profiles.freeName(
            base: requested.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        // Save as New makes it live, so Use takes it in place — and
        // claims again where this claim failed, throwing it last.
        _ = try landing { try persistProfile(named: name, modes: nil) }
        try useForNewScreens(named: name, order: order, alwaysUse: alwaysUse)
        return name
    }
}
