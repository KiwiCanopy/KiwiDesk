import Foundation

/// Maps API names to structured documentation records (#1033).
/// Order is the tables' own declaration order, never
/// alphabetical — flattening it into one alphabetical run is
/// half of what #1033 was filed about.
extension APIReference {
    /// Command group section in command listing.
    public struct APIGroup: Sendable, Equatable {
        public let name: String
        public let entries: [APIEntry]
    }

    /// All command groups in display order.
    public static let groups: [APIGroup] =
        [APIGroup(name: coreGroup, entries: coreEntries)]
        + namespaces.keys.sorted().map { table in
            APIGroup(
                name: table,
                entries: namespaceEntries(of: table)
            )
        }

    /// Flattened list of all command entries.
    public static let entries: [APIEntry] = groups.flatMap(
        \.entries
    )

    /// Looks up command entry by canonical name or alias.
    public static func entry(named name: String) -> APIEntry? {
        entriesByName[name]
    }

    /// Name and alias lookup index for fast entry resolution.
    private static let entriesByName: [String: APIEntry] =
        entries.reduce(into: [:]) { table, entry in
            table[entry.qualifiedName] = entry
            for alias in entry.aliases { table[alias] = entry }
        }

    /// Core command entries. A record missing for a name falls
    /// back to a pending record rather than dropping the command —
    /// the listing must never be shorter than the API
    /// (`APIRecordCensusTests` names the missing key,
    /// `APIRecordFilledTests` asserts no record stays pending).
    static var coreEntries: [APIEntry] {
        var aliases: [String: [String]] = [:]
        var order: [String] = []
        for entry in commands {
            if aliases[entry.command] == nil {
                order.append(entry.command)
            }
            aliases[entry.command, default: []].append(entry.lua)
        }
        let records = coreRecords
        var result = order.map { command -> APIEntry in
            let spellings = aliases[command] ?? [command]
            let canonical =
                spellings.contains(command)
                ? command : (spellings.first ?? command)
            return APIEntry(
                group: coreGroup,
                name: canonical,
                command: command,
                aliases: spellings.filter { $0 != canonical },
                channel: .both,
                record: records[command] ?? Self.pendingRecord
            )
        }
        // One in a namespace is listed with its table.
        result += cliOnly.filter { !$0.contains(".") }.map { name in
            APIEntry(
                group: coreGroup,
                name: name,
                command: name,
                aliases: [],
                channel: .cli,
                record: records[name] ?? Self.pendingRecord
            )
        }
        result += luaOnly.map { name in
            APIEntry(
                group: coreGroup,
                name: name,
                command: nil,
                aliases: [],
                channel: .lua,
                record: luaOnlyRecords[name] ?? Self.pendingRecord
            )
        }
        return result
    }

    /// Namespace table command entries in declaration order.
    static func namespaceEntries(of table: String) -> [APIEntry] {
        let records = namespaceRecords[table] ?? [:]
        return (namespaces[table] ?? []).map { function in
            APIEntry(
                group: table,
                name: function,
                command: "\(table).\(function)",
                aliases: [],
                channel: cliOnly.contains("\(table).\(function)")
                    ? .cli : .both,
                record: records[function] ?? Self.pendingRecord
            )
        }
    }

    /// Fallback record when documentation is pending
    /// (`APIRecord.pendingSummary`).
    private static let pendingRecord = APIRecord(
        APIRecord.pendingSummary
    )

    /// Socket-only command without a KiwiDesk table mapping.
    public static let socketOnlyCommand = "subscribe"

    /// The one register of commands Lua never registers — the
    /// CLI/IPC channel's alone. `subscribe` binds the client to an
    /// event stream and `SocketServer` answers it ahead of
    /// dispatch; `prepare_restart` is dispatched by `execute` and
    /// announces a stop as an in-place restart, which a config
    /// calling it would do by accident (#930).
    /// `get_work_counters` is a measuring instrument (#1508): a
    /// config polling it would count its own work.
    /// `self_test` reads the WindowServer once per private path
    /// (#1889) — a diagnostic, never a config's to call.
    /// `keep_settings` writes the live profile's file from a
    /// change report's ids (#1685); a config owns its own values,
    /// and `revert_settings` (#2411) is its twin.
    /// `export_setup` and `restore_setup` (#2517) are Settings'
    /// backup from the command line; a config restoring a backup
    /// on every load is a loop, and so is a config resetting
    /// (#4186): `reset_all_settings` and `discard_saved_arrangement`.
    /// `restore_starter` (#4360) would rebuild the Starter on every
    /// load, and `renumber_screen` swap two screens back.
    /// The rename and move verbs (#4362) write the live profile.
    /// `export_log` (#4364) would overwrite its file on every load,
    /// and the tour, the report and the quit (#4365) would come back
    /// with each. The app-wide switches (#4366) are Settings' own,
    /// and a shift moves the Mac's screens. The sync verbs (#4370)
    /// copy whole configurations, `init.lua` itself among them,
    /// and `adopt_config` (#4372) rewrites it. A look or palette file
    /// (#4361) would be written or added again on every load, as a
    /// bundled look's copy would (#4368), and the shared-look switch
    /// writes profiles, as a `layer.*` edit does (#4367), where Lua has
    /// `define_layer`, and as the shortcut base (#4363) and a
    /// row's reach do (#4369); a namespaced name stands in its table's
    /// list too.
    public static let cliOnly: [String] = [
        socketOnlyCommand,
        ServiceManager.prepareRestartCommand,
        "get_work_counters",
        PrivatePathSelfTest.command,
        KiwiCore.keepSettingsCommand,
        KiwiCore.revertSettingsCommand,
        KiwiCore.takeOverHyperRemapCommand,
        KiwiCore.setShortcutBaseCommand,
        KiwiCore.setReachCommand,
        KiwiCore.exportSetupCommand,
        KiwiCore.restoreSetupCommand,
        KiwiCore.resetAllSettingsCommand,
        KiwiCore.discardSavedArrangementCommand,
        KiwiCore.restoreStarterCommand,
        KiwiCore.renumberScreenCommand,
        KiwiCore.renameSpaceCommand,
        KiwiCore.moveSpaceCommand,
        KiwiCore.renameLineupCommand,
        KiwiCore.moveLineupCommand,
        KiwiCore.exportLogCommand,
        KiwiCore.openTourCommand,
        KiwiCore.reportProblemCommand,
        KiwiCore.quitKiwiDeskCommand,
        KiwiCore.setLanguageCommand,
        KiwiCore.setAppAppearanceCommand,
        KiwiCore.setOpenAtLoginCommand,
        KiwiCore.setAutoInstallCommand,
        KiwiCore.shiftScreensCommand,
        KiwiCore.getSyncStatusCommand,
        KiwiCore.setSyncFolderCommand,
        KiwiCore.setSyncFollowingCommand,
        KiwiCore.syncFromThisMacCommand,
        KiwiCore.syncFromFolderCommand,
        KiwiCore.adoptConfigCommand,
        KiwiCore.exportLookCommand,
        KiwiCore.importLookCommand,
        KiwiCore.setLookWallpaperCommand,
        KiwiCore.setLookSharedCommand,
        KiwiCore.exportPaletteCommand,
        KiwiCore.importPaletteCommand,
        KiwiCore.addLayerCommand,
        KiwiCore.renameLayerCommand,
        KiwiCore.setLayerIconCommand,
        KiwiCore.deleteLayerCommand,
    ]
}
