import Foundation

/// A page's rules, shortcuts and gestures once its Space renames are
/// taken back (#4435).
extension RenameRecord {
    /// `page` with every Space rename out of its entries, each by its own
    /// record: by name alone, an entry a deleted Space left would go to
    /// the Space that took its name. Rules and gestures that landed have
    /// no record from before, so they go on by `names`, saved name →
    /// drafted name. The lineups keep theirs.
    public func takingSpacesBack(
        _ page: GuiConfig,
        names: PageRenames
    ) -> GuiConfig {
        var landed = PageRenames()
        if let since = spacesSinceLanding.map(RenameLog.init) {
            for (saved, drafted) in names.spaces {
                guard let name = since.storedName(of: drafted) else {
                    continue
                }
                landed.spaces[name] = saved
            }
        }
        // An entry no rename changed may name a new Space, which took a
        // landed one's old name (#4485).
        let files = PageRenames(spaces: landedSpaces)
        let unmoved = PageRenames(
            spaces: landedSpaces.filter {
                keyHalf.fileSpaces.storedName(of: $0.key) != nil
            }
        )
        func space(_ space: SpaceID, _ place: Place) -> SpaceID {
            let was = unrenamed(space, at: place)
            let names = was == space ? unmoved : files
            return landed.spaces[was] ?? names.spaces[was] ?? was
        }
        func lua(_ lua: String, _ place: Place) -> String {
            guard LineupLuaArg.target(of: lua) == nil else { return lua }
            var was = unrenamed(lua, at: place)
            let names = was == lua ? unmoved : files
            // A move call's Space goes back, its lineup stays (#4472).
            if let now = LineupLuaArg.named(in: lua),
                let old = LineupLuaArg.named(in: was)
            {
                was = LineupLuaArg.secondRenamed(was, from: old, to: now)
            }
            was = names.renamed(was)
            return place.family == .shortcut ? was : landed.renamed(was)
        }
        let back = returning(to: page)
        var page = page
        page.appRules = page.appRules.reduce(into: [:]) {
            let place = Place(.appRule, AppRuleOverride.bareKey($1.key))
            $0[$1.key] = space($1.value, place)
        }
        page.titledAppRules = page.titledAppRules.reduce(into: [:]) {
            let place = Place(
                .titledRule,
                AppTitleRule.normalizedRule($1.key)
            )
            $0[$1.key] = space($1.value, place)
        }
        page.gesture = page.gesture.mapLayers { layer, map in
            var map = map
            for (key, entry) in map.entries {
                guard case .bound(let action) = entry else { continue }
                let spelling = LayerGestureKey(layer, key).spelling
                map[key] = .bound(
                    action.mappingArms { arm, text in
                        lua(text, Place(.gesture, spelling, arm: arm))
                    }
                )
            }
            return map
        }
        for at in page.layers.indices {
            page.layers[at].bindings = page.layers[at].bindings.map { row in
                row.mappingEndKeys { end in
                    end.running(lua(end.lua, Place(end)))
                } ?? row
            }
            page.layers[at].bindings += back[at].filter {
                LineupLuaArg.target(of: $0.lua) == nil
            }.map { row in
                row.mappingEndKeys { $0.running(files.renamed($0.lua)) }
                    ?? row
            }
        }
        return page
    }
}
