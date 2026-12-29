import Foundation
import KiwiDeskCore

extension SettingsModel {
    /// The reach the draft encodes a row at when nothing is picked —
    /// the encoder's own `RuleReachDraft.defaultReach`, one copy. nil
    /// where the key's stored rule is not the row's (#4419): that rule's
    /// reach says nothing of this one's, so every pick is recorded.
    func storedDefault(
        _ family: RuleFamily,
        _ app: String
    ) -> RuleReach? {
        let standard = plainDefault(family, app)
        let row = ReachSubject(family: family, key: family.key(app))
        guard let standard, family.canMove, let origin = storedRule(of: row)
        else { return standard }
        return renamed(standard, from: origin, to: row, by: renameReach)
    }

    /// The same without what a rename narrows (#4441).
    func plainDefault(
        _ family: RuleFamily,
        _ app: String
    ) -> RuleReach? {
        guard let stored = layeredReach, let editing = reachProfile
        else { return nil }
        let key = family.key(app)
        let row = ReachSubject(family: family, key: key)
        guard !isForeign(row) else { return nil }
        switch family {
        case .space:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.appRules,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        case .titledSpace:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.titledAppRules,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        case .float:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.floatRules,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        case .key:
            return UUID(uuidString: key).flatMap {
                encodedReach?.keyReach.rows[$0]?.standard
            }
        case .scroll:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.scrollGestures,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        case .gesture:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.gestures,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        case .history:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.spaceHistory,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        case .wrap:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.focusWrap,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        case .cycle:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.modeCycle,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        case .tile:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.tileRules,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        case .autoFloat:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.floatAutomatically,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        case .tilingStart:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.tilingStart,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        case .tilingOffHides:
            return RuleReachDraft.defaultReach(
                of: key,
                in: stored.tilingOffHides,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        }
    }

    /// `standard` for the page's `row`, which the files have at
    /// `stored`: less the profiles that keep the name a rename in the
    /// draft took from it (#4441).
    func renamed(
        _ standard: RuleReach,
        from stored: ReachSubject,
        to row: ReachSubject,
        by renames: RenameReach
    ) -> RuleReach {
        guard !renames.record.isEmpty, let files = layeredReach,
            let editing = reachProfile
        else { return standard }
        if row.family == .gesture {
            return renames.reach(
                standard,
                of: files.gestures.resolved(stored.key, for: editing),
                as: pageGesture(row.key),
                at: row.key
            )
        }
        return renames.reach(
            standard,
            of: files.spaceRule(stored, for: editing),
            as: pageSpace(row),
            at: row.place
        )
    }

    /// The profiles a rename alone left the page's `row` to, nil where it
    /// left the reach as it was, which is `usual`: nobody asked about the
    /// others, so its trash keeps to these (#4441).
    func renamedReach(_ row: ReachSubject)
        -> (usual: RuleReach, reach: RuleReach)?
    {
        let renames = renameReach
        guard !renames.record.isEmpty, row.family.canMove,
            let origin = storedRule(of: row),
            let files = layeredReach, let editing = reachProfile
        else { return nil }
        let (usual, reach): (RuleReach, RuleReach)
        switch origin.family {
        case .gesture:
            let old = files.gestures.resolved(origin.key, for: editing)
            usual = files.gestures.reach(of: origin.key, editing: editing)
            reach =
                pageGesture(row.key).map {
                    renames.reach(usual, of: old, as: $0, at: row.key)
                } ?? renames.reach(usual, leaving: old, at: row.key)
        default:
            let old = files.spaceRule(origin, for: editing)
            usual =
                origin.family == .space
                ? files.appRules.reach(of: origin.key, editing: editing)
                : files.titledAppRules.reach(of: origin.key, editing: editing)
            reach =
                pageSpace(row).map {
                    renames.reach(usual, of: old, as: $0, at: row.place)
                } ?? renames.reach(usual, leaving: old, at: row.place)
        }
        return reach == usual ? nil : (usual, reach)
    }

    /// The Space the page's rule `row` names.
    func pageSpace(_ row: ReachSubject) -> SpaceID? {
        let rules =
            row.family == .space ? config.appRules : config.titledAppRules
        return rules.first { row.family.key($0.key) == row.key }?.value
    }

    func pageGesture(_ key: String) -> GestureAction? {
        RuleReachTable<GestureAction>.gestureSeedsUnder(
            config.gesture,
            shortcutBase: config.shortcutBase
        )[key]
    }
}

extension RuleReachSnapshot {
    /// The Space `profile`'s rule `row` names, bare or titled.
    func spaceRule(_ row: ReachSubject, for profile: String)
        -> SpaceID?
    {
        switch row.family {
        case .space: appRules.resolved(row.key, for: profile)
        case .titledSpace: titledAppRules.resolved(row.key, for: profile)
        default: nil
        }
    }
}

extension ReachSubject {
    /// Where the rename record files the row: a Space rule's or a
    /// gesture's (`RuleFamily.canMove`).
    var place: RenameRecord.Place {
        switch family {
        case .space: .init(.rule, key)
        case .titledSpace: .init(.titledRule, key)
        default: .init(.gesture, key)
        }
    }
}
