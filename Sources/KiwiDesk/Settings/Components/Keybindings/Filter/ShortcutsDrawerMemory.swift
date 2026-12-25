import SwiftUI

/// What each drawer on the Shortcuts page was before a filter opened
/// it, by id (#4152). Kept outside the drawers, whose views leave
/// while nothing in them matches, on `ShortcutsPageState`, so both
/// landing doors reach it. Not observed.
@MainActor
final class ShortcutsDrawerMemory {
    /// What the user made of a drawer while no filter was live; it
    /// beats `atRest`, which may change under a drawer never touched.
    private var byHand: [String: Bool] = [:]
    /// The state a live filter found, until the drawer is back in it.
    private var found: [String: Bool] = [:]
    /// The state under the live text, so a rebuilt view keeps a
    /// drawer the user closed there.
    private var filtered: [String: Bool] = [:]
    /// The state last handed out, whose echo is no user's toggle.
    private var handed: [String: Bool] = [:]
    private var text = ""

    /// The state a drawer's view draws as it appears.
    func arrive(
        _ id: String,
        isOpen: Bool,
        atRest: Bool,
        text: String
    ) -> Bool {
        take(text)
        guard !text.isEmpty else {
            let was = found.removeValue(forKey: id) ?? isOpen
            return hand(id, byHand[id] ?? (was || atRest))
        }
        if found[id] == nil { found[id] = isOpen || atRest }
        return hand(id, filtered[id] ?? true)
    }

    /// The state after the filter's text changed under the drawer.
    func typed(
        _ id: String,
        isOpen: Bool,
        from before: String,
        to now: String
    ) -> Bool {
        take(now)
        guard !now.isEmpty else {
            let was = found.removeValue(forKey: id) ?? isOpen
            return hand(id, byHand[id] ?? was)
        }
        if before.isEmpty, found[id] == nil { found[id] = isOpen }
        return hand(id, true)
    }

    func toggled(_ id: String, isOpen: Bool, text: String) {
        guard handed.removeValue(forKey: id) != isOpen else { return }
        if text.isEmpty {
            byHand[id] = isOpen
        } else {
            take(text)
            filtered[id] = isOpen
        }
    }

    /// A row opened in the drawer: a filter clearing leaves it open.
    func keepOpen(_ id: String) { byHand[id] = true }

    /// A landing or the page leaving: a drawer the filter opened then
    /// stays open, since the row landed on may stand in it.
    func forget() {
        byHand = [:]
        found = [:]
        filtered = [:]
        handed = [:]
    }

    private func hand(_ id: String, _ isOpen: Bool) -> Bool {
        handed[id] = isOpen
        return isOpen
    }

    private func take(_ now: String) {
        guard now != text else { return }
        text = now
        filtered = [:]
    }
}

private struct ShortcutsDrawerMemoryKey: EnvironmentKey {
    static let defaultValue: ShortcutsDrawerMemory? = nil
}

extension EnvironmentValues {
    var shortcutsDrawerMemory: ShortcutsDrawerMemory? {
        get { self[ShortcutsDrawerMemoryKey.self] }
        set { self[ShortcutsDrawerMemoryKey.self] = newValue }
    }
}

/// A drawer's arrival and its behaviour under the filter: open on
/// arrival where `atRest` says so, open while a filter's rows are in
/// it, and back to what it was once the filter clears. The container
/// is never swapped (#1125).
private struct FilteredDrawer: ViewModifier {
    let id: String
    @Binding var isExpanded: Bool
    let atRest: Bool
    @Environment(\.shortcutsFilter) private var filter
    @Environment(\.shortcutsDrawerMemory) private var memory

    func body(content: Content) -> some View {
        content
            .onAppear {
                isExpanded =
                    memory?.arrive(
                        id,
                        isOpen: isExpanded,
                        atRest: atRest,
                        text: filter.text
                    ) ?? (isExpanded || atRest)
            }
            .onChange(of: filter.text) { before, now in
                guard let memory else { return }
                isExpanded = memory.typed(
                    id,
                    isOpen: isExpanded,
                    from: before,
                    to: now
                )
            }
            .onChange(of: isExpanded) { _, open in
                memory?.toggled(id, isOpen: open, text: filter.text)
            }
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
