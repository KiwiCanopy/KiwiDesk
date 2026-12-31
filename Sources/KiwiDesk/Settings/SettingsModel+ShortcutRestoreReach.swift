import Foundation
import KiwiDeskCore

/// Shortcuts' Restore Defaults as the key reach table sees it
/// (#3248): the default layer's rows keyed by `layer␟lua`, so the
/// Save writes the restore as far as the dialog's answer.
extension SettingsModel {
    /// The default layer's shared seeds, by action; nil without a
    /// default layer. A seed row
    /// a profile's own Spaces or resize step spell otherwise — a
    /// digit row, a resize row — is that profile's, so only the rows
    /// every profile's seed agrees on are shared or asked about.
    var shortcutRestore: [String: String]? {
        guard
            config.layers.contains(where: {
                $0.name == KeyLayer.defaultName
            })
        else { return nil }
        return sharedShortcutSeeds()
    }

    /// Records the reach of a restore the page already shows, whose
    /// default layer held `before`; an earlier edit keeps its own. A seed
    /// every profile's agrees on goes as far as the answer, every other
    /// new row to this profile alone, and a row that went leaves this
    /// page alone, save one a shared seed replaces everywhere.
    func stageShortcutRestore(
        _ seeds: [String: String],
        over before: [KeyBinding],
        reach: RestoreReach
    ) {
        guard let stored = layeredReach, let editing = reachProfile
        else { return }
        var edits = reachEdits
        edits.pruneRows(to: config.layers)
        let restored = ShortcutRestore.reach(
            of: keyPageDraft(of: editing),
            over: stored,
            before: before,
            sharing: reach == .everyProfile ? seeds : [:]
        )
        for (id, removal) in restored.removals {
            edits.removal[.key, default: [:]][id.uuidString] = removal
        }
        for (id, pick) in restored.picks {
            edits.reach[.key, default: [:]][id.uuidString] =
                ReachPick(reach: pick)
        }
        reachEdits = edits
    }

    /// The other profiles that changed a shared seed row of the
    /// default layer — whose answer a restore must ask for (#3248 ▸
    /// Amendment). Empty without a checklist.
    var shortcutsRestoreChangedElsewhere: [String] {
        guard let reach = encodedReach, let editing = reachProfile,
            let restore = shortcutRestore
        else { return [] }
        return reach.keyLayers.profilesAway(
            from: restore,
            editing: editing
        )
    }

    /// The rows of their own the other profiles lose to "every
    /// profile" (#3248): a row on a chord a shared seed takes over.
    /// Zero without a checklist.
    var shortcutsRestoreLostElsewhere: Int {
        guard let reach = encodedReach, let editing = reachProfile,
            let restore = shortcutRestore
        else { return 0 }
        return reach.keyLayers.lostSharing(restore, editing: editing)
            .values.reduce(0, +)
    }

    /// The page's seed, keyed, less every row another profile's own
    /// seed spells differently; a profile whose file will not read
    /// narrows nothing, its write being refused at the Save.
    private func sharedShortcutSeeds() -> [String: String] {
        let others = Set(layeredReach?.keyLayers.profiles ?? [])
            .subtracting([reachProfile].compactMap { $0 })
        // One pass over the files, the read the reach snapshot takes.
        return ShortcutRestore.sharedSeeds(
            shippedDefaults(on: config.shortcutBase),
            others: core.profiles.allProfiles().filter {
                others.contains($0.name)
            }.map {
                shippedDefaults(
                    on: config.shortcutBase,
                    spaces: $0.spaces,
                    resizeStep: $0.settings.resizeStep,
                    switcher: restoredSwitcherChord
                )
            }
        )
    }
}
