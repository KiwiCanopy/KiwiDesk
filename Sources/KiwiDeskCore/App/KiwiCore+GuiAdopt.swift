import Foundation

/// The Lua-to-GUI adoption (#355): a hand-written `init.lua` moves
/// under GUI management, its live values seeding `gui.json`.
extension KiwiCore {
    /// Recovers the live keybindings as editable modes (#4): each
    /// bound combo plus its action text, sliced from the source
    /// file via `debug.getinfo`. Rows come back as `.custom`; the
    /// GUI classifies known catalog actions afterwards. Returns at
    /// least the default mode (empty when nothing is bound or the
    /// interpreter is unavailable).
    public func recoverKeybindings() -> [KeyLayer] {
        guard let lua else { return [KeyLayer.defaultLayer] }
        return KeybindingImporter.layers(
            from: keys,
            interpreter: lua,
            readFile: KeybindingImporter.readSource
        )
    }

    /// Migrates a hand-written config into GUI management: the
    /// settings, rules, and keybindings the seeded `gui.json` now
    /// owns are commented out as a dated backup, while harmless
    /// custom Lua (event hooks, helpers) is kept **live** so
    /// integrations keep firing (#355; no managed block is
    /// generated, #55). Gaps, layouts, rules, and keybindings
    /// carry over from the live (executed) state — bindings are
    /// recovered from the file via `recoverKeybindings`; any that
    /// can't be read back stay only in the commented backup.
    /// `classifying` sorts the recovered rows into actions (the GUI's
    /// catalog), after which each navigation action keeps one chord
    /// before the one write (#1807). Returns the seeded model now
    /// under GUI ownership and the chords it left out.
    @discardableResult
    public func adoptConfigIntoGui(
        classifying: (inout GuiConfig) -> Void
    ) throws -> (config: GuiConfig, dropped: [NavigationChords.Dropped]) {
        try requireRunInitLua()
        let original =
            (try? String(
                contentsOf: configURL,
                encoding: .utf8
            )) ?? ""
        var config = guiConfigSeed()
        // The adoption comments out `define_lineup`, so what the
        // script declared becomes the stored lineups (#3821); a
        // temporary one stays out, as its Spaces do (#4234).
        config.lineups = lineups.configured
        classifying(&config)
        let dropped = NavigationChords.deduplicate(&config)
        // Before the ledger records a store that cannot land (#2325).
        if let refusal = guiConfigStore.newerFormat() { throw refusal }
        // The write drops gui.json's retired pocket group, and a
        // hybrid setup's load never crossed it (#2978, #3792).
        Self.crossPocketVisibility(
            gui: guiConfigStore,
            profiles: profiles,
            log: onLog
        )
        // The executed values travel with the rest (#1741).
        storeLiveAppWide()
        try guiConfigStore.saveIncludingBindings(config)
        stripLegacyAppWide()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let file = ManagedConfig.adopt(
            original: original,
            date: formatter.string(from: .now)
        )
        try FileManager.default.createDirectory(
            at: configDirectory,
            withIntermediateDirectories: true
        )
        try file.write(
            to: configURL,
            atomically: true,
            encoding: .utf8
        )
        // The reload reset the sparse tiling state and the
        // managed block no longer re-declares it (#36); the
        // executed original's tiling goes back on top so adopt
        // preserves the live arrangement until it is saved as a
        // profile.
        loadConfig(.overlaying(config))
        return (config, dropped)
    }

    /// Runs an `init.lua` edited since its last load, and refuses one
    /// that did not run to its end. An adoption comments the file out
    /// and stores what ran, so a setting that never ran would be lost
    /// (#4372).
    func requireRunInitLua() throws(AdoptionRefusal) {
        if let ran = appVerbs.ranInitLua {
            let onDisk: Data
            do {
                onDisk = try Data(contentsOf: configURL)
            } catch {
                throw .unreadable(error)
            }
            if onDisk != ran { loadConfig() }
        }
        for issue in configIssues {
            switch issue.kind {
            case .luaError, .luaVMUnavailable: throw .stopped(issue)
            default: continue
            }
        }
    }
}

/// Why `init.lua` cannot be adopted now, as structure (#96).
public enum AdoptionRefusal: Error, Sendable {
    /// It is gone, or cannot be read.
    case unreadable(any Error)
    /// It did not run to its end; the issue names why.
    case stopped(ConfigIssue)
}
