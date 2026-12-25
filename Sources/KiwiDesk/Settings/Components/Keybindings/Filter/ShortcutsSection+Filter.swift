import KiwiDeskCore
import SwiftUI

/// The Shortcuts page's filter (#4152): its field, what it leaves,
/// and the line closing a filtered part.
extension ShortcutsSection {
    func filter(_ expander: ShortcutsFamilyRows) -> ShortcutsFilter {
        filterHold.filter(
            model.nav.shortcutsFilter,
            layer: selected,
            segment: segment,
            open: model.nav.openRow?.id.uuidString,
            reloads: model.shortcutsPage.reloads,
            words: .current,
            entries: ShortcutsFilterRows.of(
                model,
                expander: expander,
                bindings: model.shortcutsLayerBindings,
                layer: selected
            ).all
        )
    }

    var filterField: some View {
        SettingsSearchField(
            text: $model.nav.shortcutsFilter,
            focus: $filterFocused,
            onMove: nil,
            onCommit: {},
            onTab: nil,
            shortcutHint: false,
            purpose: .shortcutsFilter
        )
        .frame(minWidth: 110, maxWidth: ShortcutsFilterWords.fieldWidth)
        .help(ShortcutsFilterWords.prompt + " (⌘F)")
        .background {
            Button("") {
                Task { @MainActor in filterFocused = true }
            }
            .buttonStyle(.plain)
            .keyboardShortcut("f", modifiers: .command)
            // Reached by its chord, never Tab (#2584).
            .focusable(false)
            .opacity(0)
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
        }
    }

    /// The empty message, then the way to the other part's matches.
    func filterFooter(
        _ filter: ShortcutsFilter,
        proxy: ScrollViewProxy
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if filter.foundNone {
                Text(ShortcutsFilterWords.none)
                    .foregroundStyle(.secondary)
            }
            if filter.elsewhere > 0,
                let other = ShortcutsSegment.allCases.first(where: {
                    $0 != segment
                })
            {
                Button(
                    L(
                        "shortcuts.filter.other_part",
                        "Matches in %1$@: %2$d",
                        other.title,
                        filter.elsewhere
                    )
                ) { show(other, proxy: proxy) }
                .buttonStyle(.link)
            }
        }
    }

    /// Speaks what the filter left, once the typing rests.
    func announce(_ filter: ShortcutsFilter) {
        filterAnnouncement?.cancel()
        filterAnnouncement = nil
        guard filter.isLive else { return }
        filterAnnouncement = DelayedAnnouncement.schedule(
            filter.foundNone
                ? ShortcutsFilterWords.none
                : L("jump.ax.results", "Results: %1$d", filter.count)
        )
    }
}

@MainActor
enum ShortcutsFilterWords {
    static let fieldWidth: CGFloat = 280

    static var prompt: String {
        L("shortcuts.filter.placeholder", "Filter by name or keys")
    }

    static var none: String {
        L("shortcuts.panel.no_match", "No shortcuts match")
    }
}

extension SettingsSearchField.Purpose {
    @MainActor static var shortcutsFilter: Self {
        Self(
            symbol: "line.3.horizontal.decrease",
            prompt: ShortcutsFilterWords.prompt,
            clear: L("shortcuts.filter.clear", "Clear filter"),
            // The page's ground nearly is the field's fill.
            edge: SettingsTheme.hairline
        )
    }
}
