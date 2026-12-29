import Foundation

/// The empty-display heal (#1175): a connected screen is never
/// left with zero spaces. Reached from the tail of the resolve,
/// total or scoped, and from the one relocation that bypasses it on
/// purpose (`move_space_to_display`); `EmptyDisplayHealSeamTests`
/// pins both call sites and the ledger's writers.
extension KiwiCore {
    /// Seeds one space on every connected display left empty: a
    /// fresh number in `StarterAllocation`'s first layout for that
    /// screen (#1018, #3294), pinned to the monitor so the next resolve
    /// keeps it. Heal, never refuse — the argument is
    /// `docs/design-decisions.md` ▸ Profiles.
    ///
    /// The seed is a temporary Space from birth (#3802), so a pin
    /// reset keeps its pin. Idempotent per monitor through
    /// `healedSpaces`: a seed that lost its pin, a held one's
    /// included, is re-pinned, its lead re-asserted, rather than
    /// another minted. Twins — two screens with one
    /// fingerprint, a pair macOS left unnumbered (#3496), which a
    /// pin cannot tell apart — stand down once the
    /// seed is pinned to that fingerprint, or every resolve would
    /// mint for the twin the pin cannot reach.
    func healEmptyDisplays(mainID: DisplayID?) {
        let displays = state.workspaces.allDisplays
        let ordered = PositionalDisplays.ordered(
            displays,
            mainID: mainID
        )
        let leads = StarterAllocation.modes(
            sizes: StarterSetup.sizes(
                displays: displays,
                mainID: mainID
            )
        )
        for (position, display) in ordered.enumerated()
        where state.workspaces.spaces(on: display.id).isEmpty {
            let lead = leads[position].first ?? .bsp
            let seed: SpaceID
            switch earlierSeed(for: display.fingerprint) {
            case .heldByTwin:
                continue
            case .reusable(let earlier):
                seed = earlier
                setSpaceMode(seed, lead, keepingSizes: false)
            case .absent:
                seed = mintedSpaceNumber()
                state.workspaces.ensureSpace(seed, mode: lead)
                healedSpaces[display.fingerprint] = seed
            }
            spacePins[seed] = display.fingerprint
            state.workspaces.assign(seed, to: display.id)
            onLog(
                "heal: display '\(display.name)' had no space — "
                    + "seeded space \(seed.raw)"
            )
        }
        for (position, display) in ordered.enumerated() {
            healEmptyAreas(of: display, lead: leads[position].first ?? .bsp)
        }
    }

    /// An area is never left with no Space either (#3517): each
    /// empty area of a split screen is seeded one, pinned to the
    /// area's key and filed in the ledger under it, reused — its
    /// lead re-asserted — and stood down for a twin exactly as a
    /// screen's seed is.
    private func healEmptyAreas(of display: Display, lead: LayoutMode) {
        let areas = state.workspaces.placements(of: display.id)
        guard areas.count > 1 else { return }
        for area in areas where state.workspaces.spaces(on: area.id).isEmpty {
            let key = area.key.description
            let seed: SpaceID
            switch earlierSeed(for: key) {
            case .heldByTwin:
                continue
            case .reusable(let earlier):
                seed = earlier
                setSpaceMode(seed, lead, keepingSizes: false)
            case .absent:
                seed = mintedSpaceNumber()
                state.workspaces.ensureSpace(seed, mode: lead)
                healedSpaces[key] = seed
            }
            spacePins[seed] = key
            state.workspaces.assign(seed, to: area.id)
            onLog("heal: area \(key) had no space — seeded \(seed.raw)")
        }
    }

    /// Retires the ledger entries a declaration has adopted
    /// (#1175): a seed the live config now names is the user's,
    /// so the heal seeds beside it rather than re-pinning it
    /// over their choice. Every apply door calls this with the
    /// set it is about to make authoritative.
    func retireHealedSpaces(declared: Set<SpaceID>) {
        healedSpaces = healedSpaces.filter {
            !declared.contains($0.value)
        }
    }

    /// Drops an EMPTY heal seed whose screen is gone: an
    /// in-between report seeds one for a screen that never
    /// settles, and an apply that keeps the profile prunes nothing.
    /// One holding windows is temporary, so the settle's choice
    /// holds it (#3802).
    func retireOrphanedHealSeeds() {
        let live = Set(liveFingerprints).union(
            state.workspaces.allPlacements.map(\.key.description)
        )
        for (fingerprint, seed) in healedSpaces
        where !live.contains(fingerprint) {
            guard state.workspaces[seed]?.windows.isEmpty ?? true,
                let other = state.workspaces.allSpaces.first(where: {
                    $0.id != seed
                })?.id
            else { continue }
            healedSpaces[fingerprint] = nil
            tiler.settings.removeSpace(seed)
            // Nothing to forward: the one Space drop (#1177).
            forwardWindows(of: seed, to: other)
        }
    }

    /// The heal's seed on `display` while it is live there and still
    /// temporary (#3802): the Space the New Screen Setup window draws
    /// for a screen the picked profile leaves empty. Nil where that
    /// profile declares its number, which is the profile's.
    func liveSeed(
        on display: Display,
        declared: Set<SpaceID>
    ) -> SpaceID? {
        guard let seed = healedSpaces[display.fingerprint],
            !declared.contains(seed),
            state.workspaces.display(of: seed) == display.id,
            isStandingHealSeed(seed, key: display.fingerprint)
        else { return nil }
        return seed
    }

    /// Drops the ledger's entry for `space`, which is ending, so a
    /// later Space of that number is never read as the seed
    /// (#3807).
    func forgetHealSeed(_ space: SpaceID) {
        healedSpaces = healedSpaces.filter { $0.value != space }
    }

    /// The ledger names a renamed seed by its new id (#4362).
    func renameHealSeed(_ old: SpaceID, to new: SpaceID) {
        healedSpaces = healedSpaces.mapValues { $0 == old ? new : $0 }
    }

    /// The heal's seeds still standing, every key's (#3807).
    var standingHealSeeds: Set<SpaceID> {
        Set(
            healedSpaces.compactMap { key, seed in
                isStandingHealSeed(seed, key: key) ? seed : nil
            }
        )
    }

    /// Whether `seed` is still the heal's for `key`: live and
    /// temporary, and unpinned, or pinned to `key` and laid out
    /// where `key` answers. One pinned elsewhere or moved off by
    /// hand is the user's (#3802, #3807).
    func isStandingHealSeed(_ seed: SpaceID, key: String) -> Bool {
        guard isTemporary(seed) else { return false }
        switch spacePins[seed] {
        case nil: return true
        case key?: return sitsOn(key: key, seed)
        default: return false
        }
    }

    /// Whether `seed`'s screen, or its area, answers to `key`
    /// (#3517) — on a twin of one fingerprint as well.
    private func sitsOn(key: String, _ seed: SpaceID) -> Bool {
        let ws = state.workspaces
        let host = ws.display(of: seed)
        return ws.allDisplays.contains {
            $0.id == host && $0.fingerprint == key
        }
            || ws.placement(of: seed).flatMap {
                ws[placement: $0]?.key.description
            } == key
    }

    private enum EarlierSeed {
        case absent
        case reusable(SpaceID)
        case heldByTwin
    }

    /// The ledger's answer for one fingerprint. A seed gone from
    /// state drops its entry; one the user pinned elsewhere, or
    /// moved off by hand (`move_space_to_display`), is theirs and
    /// the screen owes a fresh one; one pinned HERE yet sitting
    /// on a screen of this same fingerprint is on the twin.
    private func earlierSeed(for fingerprint: String) -> EarlierSeed {
        guard let earlier = healedSpaces[fingerprint] else {
            return .absent
        }
        guard state.workspaces[earlier] != nil else {
            healedSpaces[fingerprint] = nil
            return .absent
        }
        switch spacePins[earlier] {
        case nil:
            return .reusable(earlier)
        case fingerprint?:
            // `fingerprint` is a screen's or an area's key (#3517):
            // the seed is on a twin when its own placement answers
            // to the same key on another screen.
            return sitsOn(key: fingerprint, earlier)
                ? .heldByTwin : .absent
        default:
            return .absent
        }
    }
}
