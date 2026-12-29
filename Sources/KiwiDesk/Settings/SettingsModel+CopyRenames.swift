import Foundation
import KiwiDeskCore

/// Save as new profile… after a rename (#4441): the page's own profile
/// is saved with the names its file keeps, and the new one is given the
/// renamed entries.
extension SettingsModel {
    /// Puts back every rule, gesture and shortcut a rename alone changed,
    /// told one by one: a name may stand for several old ones, and an
    /// entry may have had it all along. Answers what the renames made of
    /// them.
    func takeRenamesBack() -> RenamedEntries {
        var taken = RenamedEntries()
        let renames = renameReach
        guard !renames.trail.isEmpty, let files = layeredReach,
            let editing = reachProfile
        else { return taken }
        var page = config
        func back(_ family: RuleFamily, _ app: String, _ space: SpaceID)
            -> SpaceID?
        {
            let row = ReachSubject(family: family, key: family.key(app))
            let had = storedRule(of: row).flatMap {
                files.spaceRule($0, for: editing)
            }
            return renames.explains(had, space) ? had : nil
        }
        for (app, space) in config.appRules {
            guard let had = back(.space, app, space) else { continue }
            page.appRules[app] = had
            taken.appRules[RuleFamily.space.key(app)] = space
        }
        for (rule, space) in config.titledAppRules {
            guard let had = back(.titledSpace, rule, space) else { continue }
            page.titledAppRules[rule] = had
            taken.titledAppRules[RuleFamily.titledSpace.key(rule)] = space
        }
        for key in encodedGestures.page {
            let row = ReachSubject(family: .gesture, key: key)
            guard let at = LayerGestureKey(spelling: key),
                let has = pageGesture(key), let origin = storedRule(of: row),
                let had = files.gestures.resolved(origin.key, for: editing),
                renames.explains(had, has)
            else { continue }
            page.gesture[at.layer][at.key] = .bound(had)
            taken.gestures[key] = has
        }
        takeShortcutsBack(in: &page.layers, &taken, renames.trail)
        suppressDirty = true
        config = page
        suppressDirty = false
        return taken
    }

    private func takeShortcutsBack(
        in layers: inout [KeyLayer],
        _ taken: inout RenamedEntries,
        _ trail: RenameTrail
    ) {
        let opened = cleanConfig.layers.flatMap(\.bindings)
        let page = Set(layers.flatMap(\.bindings).map(\.id))
        let gone = reachEdits.removal[.key] ?? [:]
        for at in layers.indices {
            var renamed: [KeyBinding] = []
            for (place, row) in layers[at].bindings.enumerated() {
                guard let was = opened.first(where: { $0.id == row.id }),
                    let back = trail.takingBack(row, to: was)
                else { continue }
                layers[at].bindings[place] = back
                taken.keys.append(
                    .init(layer: layers[at].name, stored: back, page: row)
                )
                renamed.append(row)
            }
            // The rename took these off the page with no trash.
            let stored =
                reachEdits.layers[layers[at].name]?.stored ?? layers[at].name
            layers[at].bindings +=
                cleanConfig.layers.filter { $0.name == stored }
                .flatMap(\.bindings).filter { row in
                    !page.contains(row.id) && gone[row.id.uuidString] == nil
                        && renamed.contains {
                            NavigationChords.sameAction($0, row)
                        }
                }
        }
    }

    /// Writes `entries` for the new profile `name` over the files as the
    /// Save left them; false where a write failed. The shared entries
    /// stay, so the `gui.json` write after it has nothing to undo.
    func giveRenamed(_ entries: RenamedEntries, to name: String) -> Bool {
        guard !entries.isEmpty, var files = core.ruleReachSnapshot() else {
            return true
        }
        files.give(entries, to: name)
        return write(files, keysLeftTo: nil) != .failed
    }
}
