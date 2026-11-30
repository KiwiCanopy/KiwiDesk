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
        let ask = handleMonitorChange(storingDefault: true)
        onNewScreenSetup(ask, announcing)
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

    /// The New Screen Setup window's preselection short of the
    /// Standard: last used with `count` screens, else the profile
    /// running now, unless it is the starter desk.
    func preselectedProfile(
        count: Int
    ) -> (profile: Profile, why: String)? {
        if let last = profiles.lastProfile(count: count) {
            return (last, "last used profile")
        }
        guard let active = profiles.active, !active.isStarterSetup,
            let running = try? profiles.read(name: active.name)
        else { return nil }
        return (running, "running profile")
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
            boundDesktop: desktop,
            fingerprints: fingerprints
        )
    }

    /// Profiles that do not know the connected count, under each
    /// count they know — what the window lists greyed where no
    /// profile has the connected count.
    public func newScreenSetupOtherCounts() -> [(count: Int, names: [String])]
    {
        let count = state.workspaces.allDisplays.count
        var others: [Int: [String]] = [:]
        for profile in profiles.allProfiles()
        where !profile.knows(count: count) {
            for known in profile.screenCounts where known > 0 {
                others[known, default: []].append(profile.name)
            }
        }
        return others.map { ($0.key, Self.byName($0.value)) }
            .sorted { $0.count < $1.count }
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

    /// The connected screens as the window draws them for `name`
    /// (nil: the Standard) in `order`: each one's number, whether
    /// the profile stores it at that number, and the Spaces the
    /// number brings through `SpacePlacement.resolve`, the resolve's
    /// own precedence. Twins take their numbers in screen order.
    public func newScreenSetupScreens(
        for name: String?,
        in order: ScreenOrder
    ) -> [NewScreenSetupScreen] {
        let displays = state.workspaces.allDisplays
        let numbered = Self.numbered(displays, in: order)
        guard let name, let profile = try? profiles.read(name: name)
        else { return standardScreens(numbered, displays: displays) }
        let mainID = PositionalDisplays.liveMainID
        let plan = SpacePlacement.numberedPlan(
            displays: displays,
            mainID: mainID
        )
        let pins = order.runtime(arrangement(of: profile, in: order))
        let mains = Set(profile.mainSpaces)
        let landing = Dictionary(
            uniqueKeysWithValues: profile.spaces.compactMap { space in
                SpacePlacement.resolve(
                    space: space,
                    pins: pins,
                    mainSpaces: mains,
                    displays: displays,
                    mainID: mainID,
                    assignment: plan
                ).map { (space, $0.display.id) }
            }
        )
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
                    landing[$0] == entry.display.id
                }
            )
        }
    }

    /// The Standard numbers left to right, so a number brings the
    /// Spaces it composed for that place.
    private func standardScreens(
        _ numbered: [(number: Int, display: Display)],
        displays: [Display]
    ) -> [NewScreenSetupScreen] {
        let composed = composeMonitorChangeFallback(displays: displays)
        let places = Self.numbered(displays, in: .leftToRight(displays))
        return numbered.map { entry in
            let place = places.first { $0.number == entry.number }
            return NewScreenSetupScreen(
                display: entry.display,
                number: entry.number,
                keeps: false,
                spaces: (composed?.spaces ?? []).filter {
                    composed?.assignment[$0] == place?.display.id
                }
            )
        }
    }

    /// `displays` with their numbers in `order`, each screen taken
    /// once, twins in screen order — `numberedScreens`' rule over an
    /// order of the window's.
    static func numbered(
        _ displays: [Display],
        in order: ScreenOrder
    ) -> [(number: Int, display: Display)] {
        var left = displays.sorted(by: ScreenOrder.precedes)
        var result: [(number: Int, display: Display)] = []
        for (index, fingerprint) in order.fingerprints.enumerated() {
            guard
                let at = left.firstIndex(where: {
                    $0.fingerprint == fingerprint
                })
            else { continue }
            result.append((index + 1, left.remove(at: at)))
        }
        return result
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
        let name = try writeCopy(&copy, requested: requested)
        try useForNewScreens(
            named: name,
            order: order,
            arrangement: arrangement,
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
        // Save as New makes it live, so Use takes it in place.
        try persistProfile(named: name, modes: nil)
        try useForNewScreens(named: name, order: order, alwaysUse: alwaysUse)
        return name
    }
}
