import Foundation
import KiwiDeskCore

/// Reference sheet band construction (#820).
extension ShortcutsReferenceBuilder {
    /// Builds standard control shortcut bands. Membership twin of
    /// the editor's grouping: row identity is single-sourced from
    /// `KeybindingCatalog`, only the GROUPING is mirrored, and a
    /// forgotten command degrades to Custom, never vanishes. A
    /// family added to the census owes this builder a band too,
    /// until it consumes the expander (`ShortcutsFamilyRows`,
    /// #678 Phase 3) — the real fix, but a panel behaviour change
    /// of its own.
    static func buildControls(
        activeLayer: String,
        spaces: [SpaceID],
        spaceIcons: [SpaceID: String],
        desktops: KeybindingCatalog.DesktopOffer = .none,
        resizeStep: Int,
        layerNames: [String],
        layerIcons: [String: String] = [:],
        lenses: [String] = [],
        lineups: [Lineup] = [],
        newLineupGap: ShortcutGap? = nil,
        rows: ([NavCommand], ShortcutGroup?) -> [ShortcutRow]
    ) -> [ShortcutSubgroup] {
        let focus =
            KeybindingCatalog.focusDirections
            + [KeybindingCatalog.screenLastRow]
            + KeybindingCatalog.spaceStepRows
            + [
                KeybindingCatalog.newSpaceRow,
                KeybindingCatalog.temporarySpaceRow,
            ]
            + KeybindingCatalog.lineupStepRows
            + lineups.map {
                KeybindingCatalog.showLineup($0.name, icon: $0.icon)
            }
            + [KeybindingCatalog.newLineup(gap: newLineupGap)]
            + KeybindingCatalog.spaceHistoryRows
            + [KeybindingCatalog.spaceLastRow]
            + KeybindingCatalog.goToSpace(spaces, icons: spaceIcons)
            + KeybindingCatalog.goToDesktop(
                desktops.desktops,
                absent: desktops.absent,
                landings: desktops.landings
            )
        let move =
            KeybindingCatalog.swapDirections
            + KeybindingCatalog.screenMoveRows
            + KeybindingCatalog.trackRows
            + KeybindingCatalog.moveToSpace(
                spaces,
                icons: spaceIcons
            )
            + KeybindingCatalog.moveToSpaceLineupRows(
                spaces,
                icons: spaceIcons
            )
            + KeybindingCatalog.offeredMoves(desktops)
        let switchLayers =
            layerNames
            .filter { $0 != activeLayer }
            .map {
                KeybindingCatalog.switchLayerCommand(
                    $0,
                    icon: layerIcons[$0]
                )
            }
        // A band names its group once: its rows are filed against it.
        func band(
            _ title: String,
            _ group: ShortcutGroup?,
            _ commands: [NavCommand]
        ) -> ShortcutSubgroup {
            ShortcutSubgroup(
                title: title,
                rows: rows(commands, group),
                group: group
            )
        }
        return [
            band(ShortcutGroup.focus.title, .focus, focus),
            band(
                ShortcutGroup.moveWindows.title,
                .moveWindows,
                move
            ),
            band(
                ShortcutGroup.layout.title,
                .layout,
                KeybindingCatalog.layoutRows
            ),
            band(
                ShortcutGroup.sizeFloat.title,
                .sizeFloat,
                KeybindingCatalog.resizeAndFloat(step: resizeStep)
            ),
            // A section of its own, empty and so dropped while no
            // KiwiVision key is bound (#2312).
            band(
                ShortcutGroup.kiwivision.title,
                .kiwivision,
                [KeybindingCatalog.toggleKiwiVision]
                    + lenses.map(KeybindingCatalog.toggleLens)
            ),
            // The bars' show/hide shortcuts (#761).
            band(
                ShortcutGroup.kiwishelf.title,
                .kiwishelf,
                [
                    KeybindingCatalog.toggleSpaceBar,
                    KeybindingCatalog.toggleAppBar,
                ]
            ),
            band(
                L("shortcuts.section.switch_layers", "Switch layers"),
                nil,
                switchLayers
            ),
        ]
        // Empty bands stay: a binding may still file into one, and
        // the reference drops what is left empty (#2544).
        .map {
            var group = $0
            group.rows = ShortcutFold.folded($0.rows)
            return group
        }
    }

    /// Builds inactive shortcut rows (`OrphanedShortcuts`, #92, #820).
    static func buildInactive(
        _ layer: KeyLayer,
        spaces: [SpaceID],
        layers: [String],
        lineups: [String],
        spaceIcons: [SpaceID: String],
        rows: ([NavCommand]) -> [ShortcutRow]
    ) -> [ShortcutRow] {
        rows(
            OrphanedShortcuts.commands(
                bindings: layer.bindings,
                spaces: spaces,
                layers: layers,
                lineups: lineups,
                icons: spaceIcons
            )
        )
    }

    static func buildLaunchRows(
        _ layer: KeyLayer,
        consumed: inout Set<UUID>
    ) -> [ShortcutRow] {
        layer.bindings
            .filter {
                AppleShortcutAction.isAppRow($0) && !$0.combo.isEmpty
            }
            .map { binding -> ShortcutRow in
                consumed.insert(binding.id)
                let bundleID = KeybindingCatalog.appBundleID(
                    from: binding.lua
                )
                let name =
                    bundleID.map {
                        KeybindingCatalog.displayName(
                            forBundleID: $0
                        )
                    } ?? binding.label
                let action = KeybindingCatalog.appShortcutAction(
                    from: binding.lua
                )
                return ShortcutRow(
                    id: binding.id.uuidString,
                    label: Self.appRowTitle(name, action),
                    combo: glyphs(binding.combo),
                    bundleID: bundleID,
                    appName: name
                )
            }
    }

    /// An Apple Shortcut key's row (#3526): its name, or its own
    /// description, and the Shortcut glyph the catalogue gives its
    /// verb.
    static func shortcutRow(_ binding: KeyBinding) -> ShortcutRow? {
        guard let name = AppleShortcutAction.name(from: binding.lua)
        else { return nil }
        return ShortcutRow(
            id: binding.id.uuidString,
            label: binding.desc.isEmpty ? name : binding.desc,
            combo: glyphs(binding.combo),
            icon: icon(for: NavCommand(label: name, lua: binding.lua))
        )
    }

    /// An Apps row's title: the app's name, or the action in words
    /// where it is not Open or Focus (#3448 ▸ Ruling), so search and
    /// VoiceOver read it with no badge to hover.
    static func appRowTitle(
        _ name: String,
        _ action: AppShortcutAction?
    ) -> String {
        switch action {
        case .gather:
            return L("shortcuts.app_row.gather", "Gather %1$@ Windows", name)
        case .openNew:
            return L("shortcuts.app_row.open_new", "New %1$@ Window", name)
        case .openOrFocus, nil:
            return name
        }
    }

    /// A binding of the user's own and the group it files into
    /// (#2544): its description in place of its Lua, its symbol
    /// where that is an SF Symbol, else the Lua mark.
    struct OwnRow {
        let row: ShortcutRow
        let group: String
    }

    /// Builds custom shortcut rows for remaining unconsumed bindings.
    static func buildCustom(
        _ layer: KeyLayer,
        consumed: Set<UUID>
    ) -> [OwnRow] {
        layer.bindings
            .filter {
                !$0.combo.isEmpty && !consumed.contains($0.id)
            }
            .map { binding in
                // An Apple Shortcut key is the user's own, filed with
                // their other keys (#3526).
                if let row = shortcutRow(binding) {
                    return OwnRow(row: row, group: binding.group)
                }
                return OwnRow(
                    row: ShortcutRow(
                        id: binding.id.uuidString,
                        label: binding.desc.isEmpty
                            ? binding.lua : binding.desc,
                        combo: glyphs(binding.combo),
                        icon: ownIcon(binding.meta),
                        monospaced: binding.desc.isEmpty
                    ),
                    group: binding.group
                )
            }
    }

    /// A sequence end key's row, its chord the drawn path (#1871);
    /// its id the end key's own, unique where a step repeats a key.
    static func sequencePathRow(
        _ end: SequenceEndKey,
        names: [String],
        label: String,
        icon: ShortcutGlyph?,
        gap: ShortcutGap? = nil,
        monospaced: Bool = false
    ) -> ShortcutRow {
        var row = ShortcutRow(
            id: "sequence:" + end.binding.id.uuidString,
            label: label,
            combo: SequencePathWords.shortened(end.path),
            icon: icon,
            monospaced: monospaced,
            gap: gap
        )
        row.spokenCombo = SequencePathWords.spoken(end.path)
        row.pathNames = names.filter { !$0.trimmed.isEmpty }
        return row
    }

    /// The names along `end`'s path: its leader's, then each branch
    /// it passes through.
    static func pathNames(
        of end: SequenceEndKey,
        in sequences: [KeyBinding]
    ) -> [String] {
        guard var node = sequences.first(where: { $0.combo == end.path[0] })
        else { return [] }
        var names = [node.label]
        for step in end.path.dropFirst().dropLast() {
            guard
                let next = node.steps?.first(where: {
                    $0.combo == step && $0.isSequence
                })
            else { break }
            names.append(next.label)
            node = next
        }
        return names
    }

    /// The end keys no catalogue row listed — the user's Lua — in
    /// Custom by path, never dropped (#1871).
    static func customSequenceRows(
        _ sequences: [KeyBinding],
        listed: Set<UUID>
    ) -> [OwnRow] {
        sequences.flatMap(\.endKeys)
            .filter {
                !$0.binding.lua.isEmpty && !listed.contains($0.binding.id)
            }
            .map { end in
                OwnRow(
                    row: sequencePathRow(
                        end,
                        names: pathNames(of: end, in: sequences),
                        label: end.binding.desc.isEmpty
                            ? end.binding.lua : end.binding.desc,
                        icon: ownIcon(end.binding.meta),
                        monospaced: end.binding.desc.isEmpty
                    ),
                    group: end.binding.group
                )
            }
    }

    /// Rows for Lua-owned chords whose action `init.lua` does not
    /// spell inline (a named handler, a C function): the chord is
    /// registered, so it is listed, under its description or a
    /// generic name (#2482, #2544).
    static func buildUnread(_ chords: [UnreadChord]) -> [OwnRow] {
        chords.map { unread in
            OwnRow(
                row: ShortcutRow(
                    id: "unread:" + unread.chord,
                    label: unread.meta.desc.isEmpty
                        ? L("shortcuts.panel.lua_function", "Lua function")
                        : unread.meta.desc,
                    combo: glyphs(unread.chord),
                    icon: ownIcon(unread.meta)
                ),
                group: unread.meta.group
            )
        }
    }

    /// A binding's own symbol where it names an SF Symbol, else the
    /// Lua mark; a name that is none is a Config Issue (#2544).
    static func ownIcon(_ meta: KeyBindingMeta) -> ShortcutGlyph {
        .symbol(meta.usableSymbol ?? LuaMark.symbol)
    }
}
