import Foundation

/// Restore Defaults over the default layer's shortcuts (#1096,
/// #3248), for the Settings page and `shortcut.restore_defaults`
/// alike. Pure: a caller hands it the rows and what a seed reads.
public struct ShortcutRestore: Sendable {
    let base: ShortcutBase
    /// Where the last-app row lands (#4096).
    let switcher: SwitcherChord
    let undoKey: String
    /// The Desktops this Mac has now (#2460).
    let desktops: [Int]

    public init(
        base: ShortcutBase,
        switcher: SwitcherChord,
        undoKey: String,
        desktops: [Int]
    ) {
        self.base = base
        self.switcher = switcher
        self.undoKey = undoKey
        self.desktops = desktops
    }

    /// What a fresh install would seed for `spaces` and `resizeStep`.
    public func seed(spaces: [SpaceID], resizeStep: CGFloat)
        -> [KeyBinding]
    {
        DefaultKeybindings.bindings(
            spaces: spaces,
            resizeStep: Int(resizeStep),
            base: base,
            undoKey: undoKey
        )
        .map { row in
            guard row.lua == KiwiHubSide.lastAppLua else { return row }
            var kept = row
            kept.combo = switcher.combo
            return kept
        }
            + desktops.compactMap {
                DefaultKeybindings.desktopRow($0, base: base)
            }
    }

    /// The chord that counts as the last-app row's default: ⌘⇥ while
    /// `rows` has that row on it and no other action is, else the
    /// seed's own. Read from the row, never from setup's answer.
    public static func switcher(keptBy rows: [KeyBinding]) -> SwitcherChord {
        let holders = rows.filter {
            SwitcherChord(combo: $0.combo) == .commandTab
        }
        guard !holders.isEmpty,
            holders.allSatisfy({ $0.lua == KiwiHubSide.lastAppLua })
        else { return .seeded }
        return .commandTab
    }

    /// `rows` once restored: the seed, then the rows that outlive it.
    public static func rows(
        _ rows: [KeyBinding],
        over seed: [KeyBinding],
        orphans: Set<String>
    ) -> [KeyBinding] {
        seed + rows.filter { survives($0, seed, orphans: orphans) }
    }

    /// Does `row` outlive a reset? Only rows the SEED authors are
    /// replaced (owner ruling) — a launcher, or a Desktop row other
    /// than Go to Desktop, the user invented is not a "customised
    /// default". Two ways a row is the seed's, and both must go: it
    /// runs a seeded action (leaving it doubles the verb), or its
    /// COMBO is a seeded chord (leaving it puts two bindings on it).
    static func survives(
        _ row: KeyBinding,
        _ seed: [KeyBinding],
        orphans: Set<String>
    ) -> Bool {
        !isSeedAction(row, seed) && !orphans.contains(row.lua)
            && !isOnSeedChord(row, seed)
    }

    /// Whether a restore takes a shortcut of the user's own: one on a
    /// chord the seed reclaims. A row that switches to something gone
    /// is none.
    public static func displaces(
        _ row: KeyBinding,
        _ seed: [KeyBinding],
        orphans: Set<String>
    ) -> Bool {
        !isSeedAction(row, seed) && !orphans.contains(row.lua)
            && isOnSeedChord(row, seed)
    }

    /// Whether `row` runs a seeded row's action, of any kind — the
    /// seed replaces it, so neither the reset keeps it nor its discard
    /// count names it (#1807).
    private static func isSeedAction(
        _ row: KeyBinding,
        _ seed: [KeyBinding]
    ) -> Bool {
        seed.contains { NavigationChords.sameAction($0, row) }
    }

    /// Combos compare through `KeyCombo`, as `digitTopUp`'s do.
    private static func isOnSeedChord(
        _ row: KeyBinding,
        _ seed: [KeyBinding]
    ) -> Bool {
        guard let combo = KeyCombo.parse(row.combo) else { return false }
        return seed.contains { KeyCombo.parse($0.combo) == combo }
    }

    /// The Lua of `rows` that reaches a Space, a layer or a lineup not
    /// named here (#92, #820); a nil list judges none of its kind. A
    /// Lua row of the user's own is never one, but for a lineup's call,
    /// which Settings names by its shape though a command stored it bare.
    public static func orphans(
        in rows: [KeyBinding],
        spaces: [SpaceID],
        layers: [String]?,
        lineups: [String]?
    ) -> Set<String> {
        Set(
            rows.filter {
                $0.kind == .navigation
                    || LineupLuaArg.target(of: $0.lua) != nil
            }.map(\.lua).filter {
                lua in
                if let layer = KeyLayerEdits.switchTarget(of: lua) {
                    return layers.map { !$0.contains(layer) } ?? false
                }
                if let lineup = LineupLuaArg.target(of: lua) {
                    return lineups.map { !$0.contains(lineup) } ?? false
                }
                return SpaceLuaArg.targetSpace(of: lua).map {
                    !spaces.contains($0)
                } ?? false
            }
        )
    }

    // MARK: - Reach

    /// The seeds every profile shares, keyed as the key table keys a
    /// row: `seed` less every row one of `others`' own seeds spells
    /// differently (#3248).
    public static func sharedSeeds(
        _ seed: [KeyBinding],
        others: [[KeyBinding]]
    ) -> [String: String] {
        func keyed(_ rows: [KeyBinding]) -> [String: String] {
            RuleReachTable<String>.combos([
                KeyLayer(name: KeyLayer.defaultName, bindings: rows)
            ])
        }
        return others.map(keyed).reduce(keyed(seed)) { shared, theirs in
            shared.filter { theirs[$0.key] == $0.value }
        }
    }

    /// How far each row a restore moved goes, by the row's id.
    public struct Reach: Equatable, Sendable {
        public var picks: [UUID: RuleReach] = [:]
        public var removals: [UUID: RuleRemoval] = [:]
    }

    /// The reach of a restore `page` already shows, whose default layer
    /// held `before`. A `sharing` seed goes to every profile, every
    /// other new row to this one alone, and a row that went leaves this
    /// page alone, save one a shared seed replaces everywhere.
    public static func reach(
        of page: KeyPageDraft,
        over stored: RuleReachSnapshot,
        before: [KeyBinding],
        sharing: [String: String]
    ) -> Reach {
        var reach = Reach()
        let was = Set(before.map(\.id))
        let change = stored.keyPageChange(page)
        for (id, left) in change.gone {
            let isReplaced = left.row.key.map { sharing[$0] != nil } ?? false
            guard isReplaced || left.isShared && was.contains(id)
            else { continue }
            reach.removals[id] = isReplaced ? .everywhere : .here
        }
        for row in change.added where !was.contains(row.id) {
            reach.picks[row.id] = .listed([page.profile])
        }
        for row in KeyRowTable.rows(page.layers) {
            guard let key = row.key, sharing[key] == row.value else {
                continue
            }
            reach.picks[row.id] = .everyProfile(stored.keyLayers.profiles)
        }
        return reach
    }
}
