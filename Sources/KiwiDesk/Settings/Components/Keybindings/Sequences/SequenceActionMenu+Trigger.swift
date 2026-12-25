import KiwiDeskCore
import SwiftUI

/// The picker's trigger: the row's one container (#3162, #3241).
extension SequenceActionMenu {
    @ViewBuilder var trigger: some View {
        if face.kind == .custom, let onEditLua {
            // Opens the Lua editor, not a menu (#3241).
            Button(action: onEditLua) {
                HStack(spacing: 4) {
                    if marksKind {
                        Image(systemName: Self.luaSymbol)
                            .accessibilityHidden(true)
                    }
                    titleText
                    if marksKind {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.caption2)
                            .foregroundStyle(SettingsTheme.ink2)
                            .accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(SequenceDashedStyle())
            .help(title)
        } else if let plainInk {
            Button {
                request = SequencePickRequest(id: face.id)
            } label: {
                HStack(spacing: GestureRowColumns.chevronGap) {
                    shortcutGlyph
                    appIcon
                    titleText
                    GesturePopUpChevrons()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(plainInk)
            .gesturePopUpHover()
            .help(title)
        } else {
            Button {
                request = SequencePickRequest(id: face.id)
            } label: {
                HStack(spacing: 4) {
                    shortcutGlyph
                    appIcon
                    commandGlyph
                    titleText
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .settingsPopUpTrigger()
            .help(title)
        }
    }

    /// The trigger's one part that gives way (#3425): the tail
    /// truncates, and the button's hover reads it whole.
    private var titleText: some View {
        Text(title)
            .lineLimit(1)
            .truncationMode(.tail)
    }

    /// An app key's icon, as the Apps section's rows draw it.
    @ViewBuilder var appIcon: some View {
        if let bundleID {
            Image(nsImage: AppIconCache.shared.icon(forBundleID: bundleID))
                .resizable()
                .frame(width: 16, height: 16)
                .accessibilityHidden(true)
        }
    }

    /// An action's catalogue glyph, as its Shortcuts row draws it.
    @ViewBuilder var commandGlyph: some View {
        if marksKind, bundleID == nil, shortcutName == nil,
            let command = catalog.command(running: face.lua),
            let glyph = ShortcutsReferenceBuilder.icon(for: command)
        {
            ShortcutGlyphView(glyph: glyph)
        }
    }

    /// An Apple Shortcut key's mark, a warning where the Shortcuts
    /// app no longer lists it (#3526).
    @ViewBuilder var shortcutGlyph: some View {
        if let shortcutName {
            AppleShortcutMark(name: shortcutName)
        }
    }

    var shortcutName: String? { face.shortcutName }

    var bundleID: String? { face.bundleID }

    var title: String { face.title(in: catalog) }
}

extension SequencePickFace {
    /// The Apple Shortcut a key runs; nil for every other key.
    var shortcutName: String? {
        guard kind == .application else { return nil }
        return AppleShortcutAction.name(from: lua)
    }

    /// The app an app key opens; nil for every other key.
    var bundleID: String? {
        guard kind == .application else { return nil }
        return KeybindingCatalog.appBundleID(from: lua)
    }

    /// The action's name, "Lua…" for the user's own, the app's name
    /// for an app key, the face's own words for a family, "Choose…"
    /// for none yet.
    @MainActor func title(in catalog: SequenceActionCatalog) -> String {
        if let title { return title }
        if kind == .custom {
            return desc.trimmed.isEmpty ? SequenceActionMenu.luaLabel : desc
        }
        if let bundleID {
            return KeybindingCatalog.displayName(forBundleID: bundleID)
        }
        if let shortcutName { return shortcutName }
        if let command = catalog.command(running: lua) {
            return command.resolvedLabel
        }
        return lua.isEmpty
            ? L("shortcuts.sequence.choose", "Choose…") : lua
    }
}
