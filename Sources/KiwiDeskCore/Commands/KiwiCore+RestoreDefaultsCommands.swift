import Foundation

/// Restore Defaults as commands (#4363 ▸ Ruling): the shortcuts'
/// writes the files at once, as every shortcut verb does, and the
/// gestures' stays live until kept, as `gesture.bind` does. The reply
/// says what the Settings question would have asked.
extension KiwiCore {
    nonisolated static let restoreShortcutsCommand =
        "shortcut.restore_defaults"
    nonisolated static let restoreGesturesCommand = "gesture.restore_defaults"

    // MARK: - Shortcuts

    /// Restores the default layer's seeded rows, on the live profile
    /// or on every one.
    func restoreShortcutDefaults(_ args: [JSONValue]) -> CommandResponse {
        guard let reach = EditReach.read(args.first) else {
            return .expected(EditReach.self)
        }
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        if reach == .everyProfile {
            do { try refuseNewerFiles() } catch {
                return .fail("shortcuts not saved: \(error)")
            }
        }
        guard let (stored, page) = shortcutPage() else {
            return Self.noShortcutPage
        }
        let opened = stored.storedKeyLayers(for: page)
        guard let at = opened.firstIndex(where: \.isDefault) else {
            return .fail("no default layer")
        }
        let before = opened[at].bindings
        let restore = ShortcutRestore(
            base: stored.gestureShortcutBase,
            switcher: ShortcutRestore.switcher(keptBy: before),
            undoKey: layoutUndoKey,
            desktops: bindableDesktops(in: desktopReading())
        )
        let saved = profiles.allProfiles()
        // The step the file holds: a resize row carries the number, and
        // an unkept one would outlive its own revert there.
        let seed = restore.seed(
            spaces: capturedSpaces.map(\.id),
            resizeStep: saved.first { $0.name == page }?.settings.resizeStep
                ?? tiler.settings.resizeStep
        )
        let shared = ShortcutRestore.sharedSeeds(
            seed,
            others: saved.filter { $0.name != page }.map {
                restore.seed(
                    spaces: $0.spaces,
                    resizeStep: $0.settings.resizeStep
                )
            }
        )
        var draft = KeyPageDraft(
            profile: page,
            isLoaded: true,
            layers: opened,
            opened: opened,
            renames: .none
        )
        let orphans = ShortcutRestore.orphans(
            in: before,
            spaces: liveOnlySpaces.shortcutSpaces(
                after: capturedSpaces.map(\.id)
            ),
            layers: opened.map(\.name),
            lineups: lineups.effective.map(\.name)
        )
        let after = ShortcutRestore.rows(before, over: seed, orphans: orphans)
        draft.layers[at].bindings = after
        let reached = ShortcutRestore.reach(
            of: draft,
            over: stored,
            before: before,
            sharing: reach == .everyProfile ? shared : [:]
        )
        draft.picks = reached.picks
        draft.removals = reached.removals
        var snapshot = stored
        snapshot.encodeKeys(draft)
        do { try saveRuleReach(snapshot, origin: .outside) } catch {
            return .fail("shortcuts not saved: \(error)")
        }
        return .ok(
            .object([
                "profile": .string(page),
                "reach": .string(reach.rawValue),
                "restored": .number(
                    Double(Self.missing(seed, from: before).count)
                ),
                "removed": .array(
                    Self.missing(before, from: after).filter { row in
                        !seed.contains { NavigationChords.sameAction($0, row) }
                    }.map(Self.shortcutEntry)
                ),
                "changed_elsewhere": .array(
                    stored.keyLayers.profilesAway(from: shared, editing: page)
                        .map(JSONValue.string)
                ),
                "removed_elsewhere": .array(
                    Self.rowsLost(from: stored, to: snapshot, but: page)
                ),
                "not_restored": .array(
                    reach == .everyProfile
                        ? Self.seedsRefused(
                            seed,
                            sharing: shared,
                            snapshot,
                            but: page
                        ) : []
                ),
                "rule_profiles": .array(
                    Self.profilesReached(by: snapshot, from: stored)
                        .map(JSONValue.string)
                ),
            ])
        )
    }

    /// The shortcuts every profile but `page` had and no longer has on
    /// any keys, a sequence with other steps included, each with its profile.
    static func rowsLost(
        from stored: RuleReachSnapshot,
        to snapshot: RuleReachSnapshot,
        but page: String
    ) -> [JSONValue] {
        stored.keyLayers.profiles.filter { $0 != page }.flatMap { name in
            let left = snapshot.keyLayers.rows(for: name)
            return stored.keyLayers.rows(for: name).filter { row in
                // A leader names its sequence, whatever tree it opens.
                !left.contains {
                    row.binding.isSequence
                        ? $0.runsAs(row)
                        : $0.sharesAction(with: row) || $0.id == row.id
                }
            }.map { elsewhere($0, name) }
        }
    }

    /// The shared seeds a profile did not take, since a key sequence of
    /// its own has the keys (#3124).
    private static func seedsRefused(
        _ seed: [KeyBinding],
        sharing shared: [String: String],
        _ snapshot: RuleReachSnapshot,
        but page: String
    ) -> [JSONValue] {
        let rows = seed.map {
            KeyRow(layer: KeyLayer.defaultName, binding: $0)
        }.filter { row in row.key.map { shared[$0] != nil } ?? false }
        return snapshot.keyLayers.profiles.filter { $0 != page }
            .flatMap { name in
                let has = snapshot.keyLayers.rows(for: name)
                return rows.filter { row in
                    !has.contains { $0.runsAs(row) }
                }.map { elsewhere($0, name) }
            }
    }

    /// `row` as a reply lists it for a profile that is not live.
    private static func elsewhere(_ row: KeyRow, _ profile: String)
        -> JSONValue
    {
        var entry = shortcutEntry(row.binding).objectValue ?? [:]
        entry["profile"] = .string(profile)
        entry["layer"] = .string(row.layer)
        return .object(entry)
    }

    /// The rows of `rows` whose chord and Lua `held` does not have.
    private static func missing(
        _ rows: [KeyBinding],
        from held: [KeyBinding]
    ) -> [KeyBinding] {
        rows.filter { row in
            !held.contains { $0.combo == row.combo && $0.lua == row.lua }
        }
    }

    // MARK: - Gestures

    /// Restores one device's seeded gestures on the default layer, the
    /// one with seeds (#3535); gestures of the user's own stay.
    func restoreGestureDefaults(_ args: [JSONValue]) -> CommandResponse {
        var keys: Set<GestureKey> = []
        let answer = withReach(Self.restoreGesturesCommand, args) {
            args,
            reach in
            guard
                let device = args.first?.stringValue.flatMap(
                    GestureInput.Device.init
                )
            else { return .refused(.expected(GestureInput.Device.self)) }
            let gestures = mouse.gestures
            let seeds = GestureSeeds.seeds(on: gestures.shortcutBase)
                .filter { $0.key.input.device == device }
            keys = Set(seeds.keys)
            var shared = gestures.base
            var own = gestures.profileOverride
            let layer = KeyLayer.defaultName
            let held = seeds.keys.contains { own?[layer][$0] != nil }
            let before = own
            for (key, action) in seeds {
                switch reach {
                case .shared:
                    shared[layer][key] = nil
                case .profile:
                    // Its own entry goes where the shared one is the
                    // seed; elsewhere it holds the seed against it.
                    let differs = shared[layer][key].map {
                        $0 != .bound(action)
                    }
                    let entry: GestureEntry? =
                        differs == true ? .bound(action) : nil
                    if entry != nil || own != nil {
                        var map = own ?? LayerGestures()
                        map[layer][key] = entry
                        own = map
                    }
                }
            }
            applyGestures(
                base: shared,
                profile: own.flatMap { $0.isEmpty ? nil : $0 },
                scrollProfile: mouse.scroll.profileOverride
            )
            noteDropped(
                seeds.keys.filter {
                    before?[layer][$0] != nil && own?[layer][$0] == nil
                }.map { LayerGestureKey(layer, $0) }
            )
            return .wrote(held: held)
        }
        guard answer.isSuccess, var data = answer.data?.objectValue else {
            return answer
        }
        data["kept_elsewhere"] = .array(
            profilesHolding(keys).map(JSONValue.string)
        )
        return .ok(.object(data))
    }

    private func noteDropped(_ keys: [LayerGestureKey]) {
        guard !keys.isEmpty, let name = profiles.currentName else { return }
        let dropped = mouse.gestures.dropped
        let earlier = dropped?.profile == name ? dropped?.keys : nil
        mouse.gestures.dropped = (name, (earlier ?? []).union(keys))
    }

    /// The keep document's paths of the own values a restore took from
    /// the live profile (`KeepJudge.dropsOwn`).
    var droppedOwnPaths: Set<[String]> {
        guard let dropped = mouse.gestures.dropped,
            dropped.profile == profiles.currentName
        else { return [] }
        return Set(
            dropped.keys.map {
                [KeepRoot.gesture] + KeepKeys.gestures.path($0.spelling)
            }
        )
    }

    /// The other saved profiles with a gesture of their own on one of
    /// `keys`, which no reach of this command touches.
    private func profilesHolding(_ keys: Set<GestureKey>) -> [String] {
        profiles.allProfiles().filter { profile in
            profile.name != profiles.currentName
                && keys.contains {
                    profile.gesture?[KeyLayer.defaultName][$0] != nil
                }
        }.map(\.name)
    }
}
