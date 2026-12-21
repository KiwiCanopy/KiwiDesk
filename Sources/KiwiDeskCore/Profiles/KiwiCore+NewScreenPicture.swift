import Foundation

/// What the New Screen Setup window's picture draws (#3648, #3644):
/// each connected screen with the Spaces it shows, where each Space
/// comes from, and which Spaces follow the main screen instead. The
/// window asks these rather than resolving a placement of its own
/// (gui-conventions.md ▸ a preview asks the engine).
extension KiwiCore {
    /// The connected screens as the window draws them for `name`
    /// (nil: the Standard) in `order`: each one's number, whether
    /// the profile stores it at that number, and the Spaces the
    /// number brings through `SpacePlacement.resolve`, the resolve's
    /// own precedence, else the heal's live seed there (#3802). The
    /// Standard draws no seed, since its door does not add one.
    /// `arrangement` is the window's edit, nil for
    /// what `newScreenSetupArrangement(for:in:)` answers. Twins take
    /// their numbers in screen order.
    public func newScreenSetupScreens(
        for name: String?,
        in order: ScreenOrder,
        arrangement edited: [SpaceID: ScreenSlotKey]? = nil
    ) -> [NewScreenSetupScreen] {
        let displays = state.workspaces.allDisplays
        let numbered = Self.numbered(displays, in: order)
        guard let name, let profile = try? profiles.read(name: name)
        else { return standardScreens(numbered, displays: displays) }
        let mainID = PositionalDisplays.liveMainID
        let pins = order.runtime(
            edited ?? arrangement(of: profile, in: order)
        )
        let landing = Dictionary(
            uniqueKeysWithValues: profile.spaces.compactMap { space in
                SpacePlacement.resolve(
                    space: space,
                    pins: pins,
                    displays: displays,
                    mainID: mainID
                ).map { (space, $0.display.id) }
            }
        )
        return numbered.map { entry in
            let spaces = profile.spaces.filter {
                landing[$0] == entry.display.id
            }
            return NewScreenSetupScreen(
                display: entry.display,
                number: entry.number,
                keeps: profile.monitorSets.contains {
                    $0.monitors.indices.contains(entry.number - 1)
                        && $0.monitors[entry.number - 1]
                            == entry.display.fingerprint
                },
                spaces: spaces,
                seed: spaces.isEmpty
                    ? liveSeed(
                        on: entry.display,
                        declared: profile.declaredSpaces
                    ) : nil
            )
        }
    }

    /// Where each of `name`'s Spaces comes from in `order` (#3644 ▸
    /// previews item 1): the screen `arrangement(of:in:)` puts it on
    /// where the profile knows the connected count, else
    /// `ScreenOrder.homes`. A Space shown off its home was moved, by
    /// the suggestion or the user. Empty for the Standard.
    public func newScreenSetupHomes(
        for name: String?,
        in order: ScreenOrder
    ) -> [SpaceID: ScreenOrder.Home] {
        guard let name, let profile = try? profiles.read(name: name)
        else { return [:] }
        guard !storesArrangement(profile, in: order) else {
            return arrangement(of: profile, in: order).mapValues {
                .screen($0.number)
            }
        }
        return order.homes(
            profile.spaceMonitorMap,
            sets: profile.monitorSets,
            counts: profile.screenCounts
        )
    }

    /// What the suggestion for `name` in `order` changes, which the
    /// window's status line names; nil for the Standard, where the
    /// profile knows the connected count, and while Later's
    /// arrangement runs instead of the suggestion.
    public func newScreenSetupChange(
        for name: String?,
        in order: ScreenOrder
    ) -> ScreenOrder.Change? {
        guard let name, let profile = try? profiles.read(name: name),
            !storesArrangement(profile, in: order),
            sessionArrangement(for: name, count: order.count) == nil
        else { return nil }
        return order.change(
            sets: profile.monitorSets,
            counts: profile.screenCounts
        )
    }

    /// Whether the window moves no Space of `name` under Use in
    /// `order`, only numbers: the profile stores an arrangement for
    /// the connected count (#3644 ▸ ruling 2026-12-03). False for the
    /// Standard (nil).
    public func newScreenSetupStoresArrangement(
        for name: String?,
        in order: ScreenOrder
    ) -> Bool {
        guard let name, let profile = try? profiles.read(name: name)
        else { return false }
        return storesArrangement(profile, in: order)
    }

    /// `name`'s Spaces that follow the main screen in `order` —
    /// those `arrangement(of:in:)` pins nowhere (#3805), or the
    /// window's edit where it has one; empty for the Standard.
    public func newScreenSetupFollowingMain(
        for name: String?,
        in order: ScreenOrder,
        arrangement edited: [SpaceID: ScreenSlotKey]? = nil
    ) -> Set<SpaceID> {
        guard let name, let profile = try? profiles.read(name: name)
        else { return [] }
        let pinned = edited ?? arrangement(of: profile, in: order)
        return Set(profile.spaces.filter { pinned[$0] == nil })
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
            let spaces = (composed?.spaces ?? []).filter {
                composed?.assignment[$0] == place?.display.id
            }
            return NewScreenSetupScreen(
                display: entry.display,
                number: entry.number,
                keeps: false,
                spaces: spaces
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
}
