import Foundation

/// The rules, shortcuts and gestures a rename takes along (#4362):
/// `rename` runs over the loaded page as Settings draws it, and what
/// it changed is written by the encoders a Settings Save uses, which
/// alone decide the other profiles a shared entry reaches (#4441).
extension KiwiCore {
    /// The files as the rename leaves them, for `saveRuleReach`, and
    /// the profiles whose rules, shortcuts or gestures it changes.
    /// Writes nothing, so the caller asks before its own first write,
    /// and asks `refuseNewerFiles` before that. Live
    /// rules and gestures are the caller's
    /// (`RuleWriteOrigin.outside`).
    func carryRename(
        _ rename: (inout GuiConfig) -> Void
    ) throws -> (snapshot: RuleReachSnapshot, reached: [String]) {
        guard var snapshot = ruleReachSnapshot(),
            let page = profiles.currentName
        else { throw SidecarError.unreadable }
        let before = snapshot
        let base = snapshot.gestureShortcutBase
        var config = GuiConfig()
        config.appRules = snapshot.appRules.resolved(for: page)
        config.titledAppRules = snapshot.titledAppRules.resolved(for: page)
        config.layers = snapshot.storedKeyLayers(for: page)
        config.gesture = RuleReachTable.gestureMap(
            over: snapshot.gestures.resolved(for: page),
            shortcutBase: base
        )
        let opened = config
        rename(&config)
        for (key, space) in config.appRules
        where space != opened.appRules[key] {
            snapshot.appRules.keep(key, value: space, at: .page, editing: page)
        }
        for (key, space) in config.titledAppRules
        where space != opened.titledAppRules[key] {
            snapshot.titledAppRules.keep(
                key,
                value: space,
                at: .page,
                editing: page
            )
        }
        if config.layers != opened.layers {
            snapshot.encodeKeys(
                KeyPageDraft(
                    profile: page,
                    isLoaded: true,
                    layers: config.layers,
                    opened: opened.layers
                )
            )
        }
        if config.gesture != opened.gesture {
            let was = before.gestures.resolved(for: page)
            let now = RuleReachTable.gestureSeedsUnder(
                config.gesture,
                shortcutBase: base
            )
            for (key, action) in now where action != was[key] {
                snapshot.gestures.keep(
                    key,
                    value: action,
                    at: .page,
                    editing: page
                )
            }
        }
        let reached = Self.profilesReached(by: snapshot, from: before)
        return (snapshot, reached)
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
