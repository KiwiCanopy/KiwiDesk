import Foundation

/// The rules, shortcuts and gestures a rename by verb takes along
/// (#4362), written as a Settings Save of the same rename writes them
/// (`carryRenames`, #4441).
extension KiwiCore {
    /// The files as `names`, renamed in the live profile, leaves them, for
    /// `saveRuleReach`, and the profiles whose rules, shortcuts or
    /// gestures it changes. Writes nothing, so the caller asks before its
    /// own first write, and asks `refuseNewerFiles` before that. Live
    /// rules and gestures are the caller's (`RuleWriteOrigin.outside`).
    func carryRename(
        _ names: PageRenames
    ) throws -> (snapshot: RuleReachSnapshot, reached: [String]) {
        guard var snapshot = ruleReachSnapshot(),
            let page = profiles.currentName
        else { throw SidecarError.unreadable }
        let before = snapshot
        snapshot.carryRenames(names, editing: page, isLoaded: true)
        return (snapshot, Self.profilesReached(by: snapshot, from: before))
    }

    /// Throws where a newer KiwiDesk wrote `gui.json` or any profile.
    /// Asked of the files and ahead of `ruleReachSnapshot`: a newer
    /// profile does not decode, so the tables leave it out and the
    /// rename would pass it by, the old name still in it.
    func refuseNewerFiles() throws {
        if let latch = guiConfigWriteLatch() { throw latch }
        for name in profiles.list() {
            if let latch = profileWriteLatch(name) { throw latch }
        }
    }

    /// The profiles a rename's write changed, whatever the family.
    static func profilesReached(
        by snapshot: RuleReachSnapshot,
        from before: RuleReachSnapshot
    ) -> [String] {
        func sameKeys(_ name: String) -> Bool {
            let now = snapshot.keyLayers.rows(for: name)
            let was = before.keyLayers.rows(for: name)
            return now.count == was.count
                && zip(now, was).allSatisfy { $0.runsAs($1) }
        }
        return before.appRules.profiles.filter { name in
            snapshot.appRules.resolved(for: name)
                != before.appRules.resolved(for: name)
                || snapshot.titledAppRules.resolved(for: name)
                    != before.titledAppRules.resolved(for: name)
                || snapshot.gestures.resolved(for: name)
                    != before.gestures.resolved(for: name)
                || snapshot.lensReach[name] != before.lensReach[name]
                || !sameKeys(name)
        }
    }

    /// Rewrites the running gestures through `transform`, the files
    /// having taken the same rename.
    func renameLiveGestures(_ transform: (LuaAction) -> LuaAction) {
        func renamed(_ all: LayerGestures) -> LayerGestures {
            all.mapLayers { _, map in map.mappingRuns(transform) }
        }
        applyGestures(
            base: renamed(mouse.gestures.base),
            profile: mouse.gestures.profileOverride.map(renamed),
            scrollProfile: mouse.scroll.profileOverride
        )
    }
}
