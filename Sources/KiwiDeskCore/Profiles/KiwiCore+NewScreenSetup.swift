import Foundation

/// The New Screen Setup window's Core half (#3648): when a screen
/// report finds a setup no profile holds and no default answers,
/// the profile last used with that many screens (else the Standard)
/// runs for the session, claiming and recording nothing, and the
/// GUI is asked. Use, Copy… and New Profile… are the deliberate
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
        let ask = handleMonitorChange(storingDefault: true)
        guard announcing, let ask else { return }
        onNewScreenSetup(ask)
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

    /// The ask a binding's load owes (#3648 ▸ Sitting A rulings 2
    /// and 3): only where the bound profile holds no setup for these
    /// screens and no other profile holds them either.
    func boundAsk(
        _ profile: Profile,
        desktop: Int,
        fingerprints: [String]
    ) -> NewScreenSetup? {
        guard profile.set(matching: fingerprints) == nil,
            !isOwnedElsewhere(fingerprints, than: profile.name)
        else { return nil }
        return NewScreenSetup(
            screenCount: fingerprints.count,
            suggested: profile.name,
            boundDesktop: desktop
        )
    }

    /// The profiles the window offers for the connected screens:
    /// every profile saved for that many, by name.
    public func newScreenSetupProfiles() -> [String] {
        let count = state.workspaces.allDisplays.count
        return profiles.allProfiles()
            .filter { $0.monitorCount == count }
            .map(\.name)
            .sorted {
                $0.localizedStandardCompare($1) == .orderedAscending
            }
    }

    /// The order `name` numbers the connected screens in, nil
    /// naming the Standard's left to right.
    public func newScreenSetupOrder(for name: String?) -> ScreenOrder {
        guard let name, let profile = try? profiles.read(name: name)
        else { return .leftToRight(state.workspaces.allDisplays) }
        return screenOrder(for: profile)
    }

    /// The connected screens as the window draws them for `name`
    /// (nil: the Standard) in `order`: each one's number, whether
    /// the profile stores it at that number, and the Spaces the
    /// number brings, by the resolve's own precedence — a Screen
    /// pin, the Main role, then the numbered plan.
    public func newScreenSetupScreens(
        for name: String?,
        in order: ScreenOrder
    ) -> [NewScreenSetupScreen] {
        let displays = state.workspaces.allDisplays
        let numbered = order.fingerprints.enumerated().compactMap {
            index,
            fingerprint in
            displays.first { $0.fingerprint == fingerprint }
                .map { (number: index + 1, display: $0) }
        }
        let mainID = PositionalDisplays.liveMainID
        guard let name, let profile = try? profiles.read(name: name)
        else {
            // The Standard numbers left to right, so a number brings
            // the Spaces it composed for that place.
            let composed = composeMonitorChangeFallback(displays: displays)
            let places = ScreenOrder.leftToRight(displays).fingerprints
            return numbered.map { entry in
                let place = displays.first {
                    $0.fingerprint == places[entry.number - 1]
                }
                return NewScreenSetupScreen(
                    display: entry.display,
                    number: entry.number,
                    keeps: false,
                    spaces: (composed?.spaces ?? []).filter {
                        composed?.assignment[$0] == place?.id
                    }
                )
            }
        }
        let plan = SpacePlacement.numberedPlan(
            displays: displays,
            mainID: mainID
        )
        let mains = Set(profile.mainSpaces)
        func screen(of space: SpaceID) -> DisplayID? {
            if let slot = profile.spaceMonitorMap[space] {
                return numbered.first { $0.number == slot.number }?
                    .display.id
            }
            if mains.contains(space) { return mainID }
            return plan[space]
        }
        return numbered.map { entry in
            NewScreenSetupScreen(
                display: entry.display,
                number: entry.number,
                keeps: profile.monitorSets.contains {
                    $0.monitors.indices.contains(entry.number - 1)
                        && $0.monitors[entry.number - 1]
                            == entry.display.fingerprint
                },
                spaces: profile.spaces.filter {
                    screen(of: $0) == entry.display.id
                }
            )
        }
    }

    /// Copy…: a new profile that starts as `source`, named from
    /// `requested`, then Use on these screens in `order`. Returns
    /// the name the copy took.
    @discardableResult
    public func copyForNewScreens(
        of source: String,
        named requested: String,
        order: ScreenOrder,
        alwaysUse: Bool
    ) throws -> String {
        var copy = try profiles.read(name: source)
        let name = try writeCopy(&copy, requested: requested)
        try useForNewScreens(named: name, order: order, alwaysUse: alwaysUse)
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
        let displays = state.workspaces.allDisplays
        guard let composed = composeMonitorChangeFallback(displays: displays)
        else {
            throw ProfileSaveError.screenCountMismatch(
                expected: 0,
                live: displays.count
            )
        }
        apply(composed: composed, forceRetile: false)
        let name = profiles.freeName(
            base: requested.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        try persistProfile(named: name, modes: nil)
        try useForNewScreens(named: name, order: order, alwaysUse: alwaysUse)
        return name
    }
}
