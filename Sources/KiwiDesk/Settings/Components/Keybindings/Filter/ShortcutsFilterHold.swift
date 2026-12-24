import KiwiDeskCore
import SwiftUI

/// The rows the filter holds on the page. Matches are worked out
/// afresh when the text, the layer or the part changes; after that a
/// row may join and never leaves, so one being recorded, cleared or
/// added stays under the hand working on it (#4152). Not observed:
/// the section's own body reads and advances it, and asking twice
/// answers the same.
@MainActor
final class ShortcutsFilterHold {
    private struct Asked: Equatable {
        let text: String
        let layer: String
        let segment: ShortcutsSegment
    }

    private var asked: Asked?
    private var shown: Set<String> = []
    private var known: Set<String> = []

    /// Each drawer's own state while no filter opens it, by id.
    var drawers: [String: Bool] = [:]

    func filter(
        _ text: String,
        layer: String,
        segment: ShortcutsSegment,
        words: @autoclosure () -> ShortcutQueryWords,
        entries: @autoclosure () -> [ShortcutsFilterEntry]
    ) -> ShortcutsFilter {
        let text = text.trimmed
        guard !text.isEmpty else {
            asked = nil
            return .off
        }
        let query = ShortcutQuery(text, words: words())
        let entries = entries()
        let ids = Set(entries.map(\.id))
        let matched = Set(entries.filter { $0.matches(query) }.map(\.id))
        let now = Asked(text: text, layer: layer, segment: segment)
        if now == asked {
            shown.formUnion(matched)
            shown.formUnion(ids.subtracting(known))
            known.formUnion(ids)
        } else {
            asked = now
            shown = matched
            known = ids
        }
        let here = entries.filter {
            shown.contains($0.id) && $0.part.segments.contains(segment)
        }
        return ShortcutsFilter(
            text: text,
            ids: Set(here.map(\.id)),
            keys: Set(here.compactMap(\.key)),
            parts: Set(here.map(\.part)),
            count: here.count { $0.counts },
            elsewhere: entries.count {
                $0.counts && matched.contains($0.id)
                    && !$0.part.segments.contains(segment)
            }
        )
    }
}

private struct ShortcutsFilterHoldKey: EnvironmentKey {
    static let defaultValue: ShortcutsFilterHold? = nil
}

extension EnvironmentValues {
    var shortcutsFilterHold: ShortcutsFilterHold? {
        get { self[ShortcutsFilterHoldKey.self] }
        set { self[ShortcutsFilterHoldKey.self] = newValue }
    }
}

/// A drawer's arrival and its behaviour under the filter: open on
/// arrival where `atRest` says so, open while a filter's rows are in
/// it, and back to what it was once the filter clears. Never forced
/// shut otherwise, and the container is never swapped (#1125).
private struct FilteredDrawer: ViewModifier {
    let id: String
    @Binding var isExpanded: Bool
    let atRest: Bool
    @Environment(\.shortcutsFilter) private var filter
    @Environment(\.shortcutsFilterHold) private var hold

    func body(content: Content) -> some View {
        content
            .onAppear {
                if filter.isLive {
                    remember(isExpanded || atRest)
                    isExpanded = true
                } else if let before = hold?.drawers.removeValue(
                    forKey: id
                ) {
                    isExpanded = before
                } else if atRest {
                    isExpanded = true
                }
            }
            .onChange(of: filter.text) { before, now in
                if now.isEmpty {
                    if let before = hold?.drawers.removeValue(forKey: id) {
                        isExpanded = before
                    }
                } else {
                    if before.isEmpty { remember(isExpanded) }
                    isExpanded = true
                }
            }
    }

    /// Kept outside the view, which leaves while nothing matches.
    private func remember(_ open: Bool) {
        guard let hold, hold.drawers[id] == nil else { return }
        hold.drawers[id] = open
    }
}

extension View {
    func filteredDrawer(
        _ id: String,
        isExpanded: Binding<Bool>,
        atRest: Bool
    ) -> some View {
        modifier(
            FilteredDrawer(id: id, isExpanded: isExpanded, atRest: atRest)
        )
    }
}
