import Foundation

/// `set_reach(id, profiles…)` (#4369 ▸ Ruling): a row's "Applies to"
/// checklist and its Save in one, over the live profile's page.
extension KiwiCore {
    nonisolated static let setReachCommand = "set_reach"
    /// The word ahead of the names for a value every profile gets.
    static let sharedReach = "shared"

    func setReach(_ args: [JSONValue]) -> CommandResponse {
        let words = args.compactMap(\.stringValue)
        guard words.count == args.count, let id = words.first,
            words.count > 1
        else {
            return .fail(
                "expected an id, then who the value applies to"
            )
        }
        guard let path = KeepPointer.path(id) else {
            return .fail("unknown id: \(id)")
        }
        if let reason = Self.withoutReach(path) { return .fail(reason) }
        if let lens = ReachTarget.lens(at: path) {
            return setLensReach(id, lens: lens, Array(words.dropFirst()))
        }
        guard let target = ReachTarget(path) else {
            return .fail("unknown id: \(id)")
        }
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        do { try refuseNewerFiles() } catch {
            return .fail("reach not saved: \(error)")
        }
        guard let (stored, page) = shortcutPage() else {
            return .fail(
                "set_reach needs a saved profile live and a config that "
                    + "init.lua does not own"
            )
        }
        let isShared = words[1] == Self.sharedReach
        let names = Set(words.dropFirst(isShared ? 2 : 1))
        let known = Set(stored.keyLayers.profiles)
        if let other = names.subtracting(known).sorted().first {
            return .fail("unknown profile: \(other)")
        }
        // Read as the word, it would give every profile the value.
        guard !isShared || !known.contains(Self.sharedReach) else {
            return .fail(
                "a profile is named shared; rename it, or name another "
                    + "profile first"
            )
        }
        guard isShared || names.contains(page) else {
            return .fail("the list must name \(page), the live profile")
        }
        let ask = ReachAsk(
            id: id,
            page: page,
            reach: isShared ? .shared(joining: names) : .listed(names),
            names: names
        )
        if let reason = Self.layerRefusal(target, ask, stored)
            ?? unkept(target, stored, page)
        {
            return .fail(reason)
        }
        switch picked(target, ask, stored) {
        case .failure(let refusal): return .fail(refusal.reason)
        case .success(let picked):
            return saveReach(picked, target, ask, over: stored)
        }
    }

    struct ReachAsk {
        let id: String
        let page: String
        let reach: RuleReach
        let names: Set<String>
    }

    private struct Picked {
        var snapshot: RuleReachSnapshot
        var standing: ReachStanding
        var reached: [String]
    }

    // MARK: - Refusals

    /// Why a path every profile shares takes no reach.
    private static func withoutReach(_ path: [String]) -> String? {
        if path.first == KeepRoot.shared {
            return "a /shared id is every profile's; name the setting "
                + "without /shared"
        }
        if path == [KeepRoot.scrollGesture, KeepFamily.stepLength] {
            return "every profile has one step length"
        }
        return nil
    }

    /// A row of a layer only some profiles have stays theirs (#2022).
    private static func layerRefusal(
        _ target: ReachTarget,
        _ ask: ReachAsk,
        _ stored: RuleReachSnapshot
    ) -> String? {
        guard let layer = target.layer, layer != KeyLayer.defaultName
        else { return nil }
        let table = stored.layerTable
        guard table.resolved(layer, for: ask.page) != nil else {
            return "unknown layer: \(layer)"
        }
        if ask.reach.isShared, table.base[layer] == nil {
            return "\(layer) is not a shared layer; share the layer first"
        }
        return ask.names.sorted().first {
            table.resolved(layer, for: $0) == nil
        }.map { "\($0) has no layer named \(layer)" }
    }

    /// Why the files cannot answer for the running values: the write
    /// reads them again, and a change nobody kept would be lost.
    private func unkept(
        _ target: ReachTarget,
        _ stored: RuleReachSnapshot,
        _ page: String
    ) -> String? {
        var paths: [[String]] = []
        switch target {
        case .shortcut, .layer: return nil
        case .tiling:
            guard !owesAppWide else {
                return "the app-wide settings are not saved yet; save them "
                    + "in Settings first"
            }
            // The write reads all three again, not the named one alone.
            paths = KeepTilingBase.allCases.filter { base in
                let live = base.live(self)
                return live.shared != base.read(stored)
                    || live.own != base.own(stored, page)
            }.map { KeepTilingBase.group + [$0.rawValue] }
        case .value: paths = unkeptPaths(stored, page)
        }
        return paths.map(KeepPointer.string).min().map {
            "\($0) has an unsaved change; keep or revert it first"
        }
    }

    // MARK: - The pick

    private func picked(
        _ target: ReachTarget,
        _ ask: ReachAsk,
        _ stored: RuleReachSnapshot
    ) -> Result<Picked, ShortcutRefusal> {
        var snapshot = stored
        var standing: ReachStanding?
        let page = ask.page
        var reached: [String]?
        switch target {
        case .value(let family, let path):
            family.pick(&snapshot, path, ask.reach, page)
            standing = family.standing(snapshot, path, page)
            reached = family.reached(
                stored,
                snapshot,
                [KeepEdit(path: path, value: nil, place: .page)]
            )
        case .tiling(let base):
            base.pick(ask.reach, in: &snapshot, editing: page)
            standing = base.standing(snapshot, page)
            reached = base.reached(from: stored, to: snapshot)
        case .shortcut(let layer, let chord):
            switch Self.pickShortcut(chord, layer, ask, &snapshot) {
            case .failure(let refusal): return .failure(refusal)
            case .success(let found): standing = found
            }
        case .layer(let name):
            switch Self.pickLayer(name, ask, &snapshot) {
            case .failure(let refusal): return .failure(refusal)
            case .success(let found): standing = found
            }
        }
        guard let standing else {
            return .failure(ShortcutRefusal(reason: "unknown id: \(ask.id)"))
        }
        return .success(
            Picked(
                snapshot: snapshot,
                standing: standing,
                reached: reached
                    ?? Self.profilesReached(by: snapshot, from: stored)
            )
        )
    }

    // MARK: - The write

    private func saveReach(
        _ picked: Picked,
        _ target: ReachTarget,
        _ ask: ReachAsk,
        over stored: RuleReachSnapshot
    ) -> CommandResponse {
        do {
            try saveRuleReach(picked.snapshot, origin: .outside)
        } catch {
            return .fail("reach not saved: \(error)")
        }
        // An outside write leaves the running rules alone. Their shared
        // and own values moved here, so both are read again.
        if case .value = target { refreshStructuredOverrides(keys: false) }
        return Self.reached(
            ask.id,
            picked.standing,
            changed: picked.reached,
            lost: Self.rowsLost(
                from: stored,
                to: picked.snapshot,
                but: ask.page
            )
        )
    }

    /// The answer of every kind of id.
    static func reached(
        _ id: String,
        _ standing: ReachStanding,
        changed: [String],
        lost: [JSONValue] = []
    ) -> CommandResponse {
        func list(_ names: [String]) -> JSONValue {
            .array(names.map(JSONValue.string))
        }
        return .ok(
            .object([
                "id": .string(id),
                "reach": .string(
                    standing.isShared ? sharedReach : "profiles"
                ),
                "profiles": list(standing.users),
                "differing": list(standing.differing),
                "rule_profiles": list(changed),
                "removed_elsewhere": .array(lost),
            ])
        )
    }
}
