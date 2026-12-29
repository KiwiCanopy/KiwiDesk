import Foundation

/// `keep_settings` (#1685 ▸ Ruling 4): the leaves a change report
/// named, written as they are live NOW — the settings, layouts,
/// fallback Space and lineups as one `LiveProfileEdit` through
/// `writeThroughLiveProfile`, whose `recordLookWrite` lands a
/// follower's look leaves in the shared look without repainting the
/// live one, and what a profile may own through the App Rules
/// page's door (`keepRules`, Ruling 6c), and the app-wide values
/// through General's (`keepAppWide`, #4461). Never `save_profile`,
/// which snapshots everything live. What it answers as kept is
/// re-judged after the write, so a write that did not land is never
/// told as kept; a leaf a load already put back is stored, so it is
/// kept without a write.
extension KiwiCore {
    /// The verb's name, read by the MCP `keep` tool and its `run`
    /// refusal so a rename cannot leave either aimed at a dead verb.
    nonisolated public static let keepSettingsCommand = "keep_settings"

    /// `keep_settings(id…)`.
    func keepSettings(_ args: [JSONValue]) -> CommandResponse {
        let strings = args.compactMap(\.stringValue)
        let paths = strings.compactMap(KeepPointer.path(_:))
        guard !strings.isEmpty, strings.count == args.count,
            paths.count == strings.count
        else {
            return .fail("expected leaf ids from a change report")
        }
        let outcome = keep(paths: paths)
        return .ok(
            keepAnswer(
                kept: outcome.kept,
                refused: outcome.refused,
                reached: outcome.reached
            )
        )
    }

    /// What one keep wrote and refused, as structure: the verb
    /// encodes it, Settings reads it (#2368).
    struct KeepOutcome {
        var kept: [TouchedLeaf]
        var refused: [TouchedLeaf]
        var reached: [String]
    }

    /// The keep itself, over leaf paths.
    func keep(paths: [[String]]) -> KeepOutcome {
        let unique = Set(paths).sorted { $0.lexicographicallyPrecedes($1) }
        let judge = keepJudge(judging: paths)
        let verdicts = unique.compactMap(judge.verdict(of:))
        let pending = verdicts.filter { $0.notKeepable == nil && !$0.stored }
        let rules = pending.filter(Self.isRuleLeaf)
        let wide = pending.filter {
            KeepPointer.path($0.id).map(KeepJudge.isAppWide) ?? false
        }
        let elsewhere = Set((rules + wide).map(\.id))
        let wanted = pending.filter { !elsewhere.contains($0.id) }
        var refused = verdicts.filter { $0.notKeepable != nil }
        let (leaves, conflicting) = keptLeaves(wanted, judge)
        refused += conflicting
        let skipped = Set(conflicting.map(\.id))
        let attempted =
            wanted.filter { !skipped.contains($0.id) } + rules + wide
        if !leaves.isEmpty {
            writeThroughLiveProfile(.kept(leaves)) {
                for (name, lineup) in leaves.lineups {
                    lineups.settle(name, as: lineup)
                }
            }
        }
        let reached = rules.isEmpty ? [] : keepRules(rules, judge: judge)
        if !wide.isEmpty { keepAppWide(wide, judge: judge) }
        // Judged again after the write: kept is what landed.
        let after = keepJudge(judging: paths)
        var kept: [TouchedLeaf] = []
        let held = verdicts.filter { $0.notKeepable == nil && $0.stored }
        for leaf in held + attempted {
            let landed = KeepPointer.path(leaf.id).map(after.holds) ?? false
            if landed {
                kept.append(leaf)
            } else {
                refused.append(Self.unwritten(leaf))
            }
        }
        return KeepOutcome(kept: kept, refused: refused, reached: reached)
    }

    /// The live values of `leaves`, and those that cannot be laid
    /// over the stored profile: where the whole set does not decode,
    /// each leaf that fails alone, then the rest if they still fail
    /// together.
    private func keptLeaves(
        _ leaves: [TouchedLeaf],
        _ judge: KeepJudge
    ) -> (KeptLeaves, [TouchedLeaf]) {
        var kept = KeptLeaves()
        var settingsLeaves: [TouchedLeaf] = []
        for leaf in leaves {
            guard let path = KeepPointer.path(leaf.id) else { continue }
            let value = KeepPointer.value(at: path, in: judge.live)
            let rest = Array(path.dropFirst())
            if path == KeepArrangement.fallbackSpace {
                kept.fallback = .init(value?.stringValue.map { SpaceID($0) })
            } else if KeepArrangement.isLineup(path) {
                kept.lineups.updateValue(
                    lineups.configured.named(rest[1]),
                    forKey: rest[1]
                )
            } else if path.first == KeepRoot.spaceModes {
                if let mode = value?.stringValue
                    .flatMap(LayoutMode.init(rawValue:))
                {
                    kept.spaceModes[SpaceID(rest[0])] = mode
                }
            } else {
                kept.settings[rest] = .some(value)
                settingsLeaves.append(leaf)
            }
        }
        guard !kept.settings.isEmpty, let stored = judge.profile,
            stored.settings.patched(kept.settings) == nil
        else { return (kept, []) }
        var refused: [TouchedLeaf] = []
        for leaf in settingsLeaves {
            guard let path = KeepPointer.path(leaf.id) else { continue }
            let rest = Array(path.dropFirst())
            let alone = kept.settings.filter { $0.key == rest }
            if stored.settings.patched(alone) == nil {
                kept.settings[rest] = nil
                refused.append(Self.refused(leaf, .conflicting))
            }
        }
        if stored.settings.patched(kept.settings) == nil {
            let rest = settingsLeaves.filter { leaf in
                !refused.contains { $0.id == leaf.id }
            }
            refused += rest.map { Self.refused($0, .conflicting) }
            kept.settings = [:]
        }
        return (kept, refused)
    }

    private static func refused(
        _ leaf: TouchedLeaf,
        _ reason: NotKeepable
    ) -> TouchedLeaf {
        TouchedLeaf(id: leaf.id, owner: leaf.owner, notKeepable: reason)
    }

    private static func unwritten(_ leaf: TouchedLeaf) -> TouchedLeaf {
        refused(leaf, .notWritten)
    }

    private func keepAnswer(
        kept: [TouchedLeaf],
        refused: [TouchedLeaf],
        reached: [String]
    ) -> JSONValue {
        let byID: (TouchedLeaf, TouchedLeaf) -> Bool = { $0.id < $1.id }
        var answer: [String: JSONValue] = [
            "kept": .array(kept.sorted(by: byID).map(\.json)),
            "not_keepable": .array(refused.sorted(by: byID).map(\.json)),
        ]
        if let name = profiles.currentName {
            answer["profile"] = .string(name)
        }
        // A shared-look leaf reaches every profile wearing it.
        if kept.contains(where: { $0.owner == .sharedLook }) {
            answer["followers"] = .array(
                followingProfiles().map { .string($0.name) }
            )
        }
        // Every profile whose rule a kept rule leaf changed.
        if kept.contains(where: Self.isRuleLeaf) {
            answer["rule_profiles"] = .array(reached.map(JSONValue.string))
        }
        return .object(answer)
    }
}
