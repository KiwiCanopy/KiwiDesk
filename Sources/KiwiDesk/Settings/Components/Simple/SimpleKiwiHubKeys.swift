import KiwiDeskCore
import SwiftUI

/// KiwiHub's keys on Simple (#2777 rulings 3–5), its first three
/// sides that are on (#4166), shown and not edited: each side's
/// glyph — the one its Shortcuts row wears — and name over its chord
/// as keycaps, in equal columns, unframed on the section's plate like
/// Look's tiles. KiwiHub is the way to every other shortcut, so its
/// keys stay what the tour taught; changing them is Advanced's, which
/// the hover names.
struct SimpleKiwiHubKeys: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        SimpleCard(
            title: L("kiwihub.name", "KiwiHub"),
            caption: L(
                "simple.kiwihub.caption",
                "The keys to find your way around"
            )
        ) {
            // A long translation stacks the sides.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) { tiles }
                VStack(alignment: .leading, spacing: 14) { tiles }
            }
        }
    }

    /// As many as fit one row.
    static func sides(on: [KiwiHubSide]) -> [KiwiHubSide] {
        Array(on.prefix(3))
    }

    /// Where a side has no shortcut.
    @MainActor static var noKey: String {
        L("simple.kiwihub.unbound", "No key")
    }

    private var tiles: some View {
        ForEach(Self.sides(on: model.core.kiwiHubSides), id: \.self) {
            tile($0).frame(maxWidth: .infinity)
        }
    }

    private func tile(_ side: KiwiHubSide) -> some View {
        let command = KeybindingCatalog.opener(of: side)
        let combo = combo(of: command)
        let chord = combo.map(ShortcutsReferenceBuilder.glyphs)
        return VStack(spacing: 8) {
            // The side, by the glyph its Shortcuts row wears and its
            // name, over its keys.
            HStack(spacing: 6) {
                ShortcutsReferenceBuilder.icon(for: command).map {
                    ShortcutGlyphView(glyph: $0)
                }
                Text(side.title)
            }
            .font(.callout)
            .foregroundStyle(SettingsTheme.ink2)
            if let combo {
                HStack(spacing: 5) {
                    ForEach(
                        Array(Self.caps(combo).enumerated()),
                        id: \.offset
                    ) { index, cap in
                        if index > 0 { ChordKeycap.plus }
                        ChordKeycap(text: cap.glyph, side: cap.side)
                    }
                }
            } else {
                Text(Self.noKey)
                    .foregroundStyle(SettingsTheme.ink3)
                    .padding(.vertical, 4)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(side.title)
        .accessibilityValue(
            chord.map(SidedChordWords.label)
                ?? Self.noKey
        )
        .help(
            chord.map { SidedChordWords.help($0) + "\n" + Self.changeHelp }
                ?? Self.changeHelp
        )
    }

    /// Where the keys change, on the pointer only (#2777 ruling 5).
    @MainActor static var changeHelp: String {
        L(
            "simple.kiwihub.change_help",
            "Change these keys in %1$@ in %2$@",
            SettingsDestination.shortcuts.title,
            SettingsRootSwitch.advancedTitle
        )
    }

    /// The default layer's combo for `command`.
    private func combo(of command: NavCommand) -> String? {
        model.config.layers.first(where: \.isDefault)?.bindings
            .first { command.runs($0.lua) && !$0.combo.isEmpty }?
            .combo
    }

    /// A combo's keycaps: one per modifier, each sided one carrying
    /// its run's side word, then the key — one rule for every chord,
    /// read from `ChordGlyphs.runs`, never from the drawn string
    /// (#2777 ruling 4).
    @MainActor static func caps(
        _ combo: String
    ) -> [(glyph: String, side: String?)] {
        guard let parsed = KeyCombo.parse(combo) else {
            return [(combo, nil)]
        }
        let chord = ChordGlyphs.runs(parsed, layoutChar: LayoutKeyGlyph.char)
        let modifiers = chord.runs.flatMap { run in
            run.glyphs.map { (String($0), run.side.map(ChordGlyphs.sideWord)) }
        }
        return modifiers + (chord.key.isEmpty ? [] : [(chord.key, nil)])
    }
}
