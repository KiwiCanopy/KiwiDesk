import Foundation

/// Where setup's ⌘⇥ question puts KiwiHub's last-app opener (#3952).
public enum SwitcherChord: CaseIterable, Sendable {
    /// ⌘⇥, taken from the macOS App Switcher.
    case commandTab
    /// The seed's own chord; macOS keeps ⌘⇥.
    case seeded

    public var combo: String {
        switch self {
        case .commandTab: "command+tab"
        case .seeded: DefaultKeybindings.windowSwitcherLastAppRow().combo
        }
    }
}

/// What became of setup's answer.
public enum SwitcherChordMove: Equatable, Sendable {
    case moved
    /// macOS refused the keyboard tap ⌘⇥ needs, so the opener is on
    /// the seed's chord.
    case refused
    /// The shortcuts are not setup's to move; nothing changed.
    case unavailable
}

extension KiwiCore {
    /// Whether this Mac holds a setup already, of either owner.
    public var hasSetup: Bool {
        guiConfigStore.exists || configHasForeignCode
    }

    /// Which of setup's two chords the last-app opener is on, or nil
    /// where the question is not setup's to ask: `init.lua` owns the
    /// shortcuts, the user moved or removed the row, another row has
    /// either chord, or a profile speaks for one of them.
    public var switcherChord: SwitcherChord? {
        guard isGuiManaged, let config = guiConfigStore.load() else {
            return nil
        }
        return switcherRow(in: config)?.chord
    }

    /// Moves the opener's row to `chord`, in place, so a Yes is the
    /// same row with another shortcut (owner, 2026-12-17).
    public func moveSwitcher(to chord: SwitcherChord) -> SwitcherChordMove {
        guard writeSwitcher(chord) else { return .unavailable }
        guard chord == .commandTab, keys.tapIsRefused else { return .moved }
        return writeSwitcher(.seeded) ? .refused : .unavailable
    }

    private func writeSwitcher(_ chord: SwitcherChord) -> Bool {
        guard isGuiManaged, var config = guiConfigStore.load(),
            let row = switcherRow(in: config)
        else { return false }
        guard row.chord != chord else { return true }
        config.layers[row.layer].bindings[row.index].combo = chord.combo
        return saveBaseShortcuts(config)
    }

    private func switcherRow(
        in config: GuiConfig
    ) -> (layer: Int, index: Int, chord: SwitcherChord)? {
        guard
            let layer = config.layers.firstIndex(where: { $0.isDefault })
        else { return nil }
        let claims = { (row: KeyBinding) in
            row.lua == KiwiHubSide.lastAppLua
                || Self.switcherChord(of: row) != nil
        }
        let rows = config.layers[layer].bindings
        let found = rows.indices.filter { claims(rows[$0]) }
        guard found.count == 1, let index = found.first,
            rows[index].lua == KiwiHubSide.lastAppLua,
            let chord = Self.switcherChord(of: rows[index]),
            !profiles.allProfiles().contains(where: {
                $0.layers?.layers.first { $0.isDefault }?
                    .bindings.contains(where: claims) == true
            })
        else { return nil }
        return (layer, index, chord)
    }

    private static func switcherChord(of row: KeyBinding) -> SwitcherChord? {
        guard let combo = KeyCombo.parse(row.combo) else { return nil }
        return SwitcherChord.allCases.first {
            KeyCombo.parse($0.combo) == combo
        }
    }
}
