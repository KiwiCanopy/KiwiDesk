import KiwiDeskCore
import SwiftUI

/// What the Clear History sheet opens with: the days a custom range
/// starts from.
struct ClipboardClearRequest: Identifiable {
    let id = UUID()
    let from: Date
    let to: Date
}

/// The sheet's way to the history: one scope serves the count and
/// the clear, so what goes is what was counted.
struct ClipboardClearDoors {
    var scope: @MainActor (ClipboardClearRange) -> ClipboardClearScope
    var tally:
        @MainActor (ClipboardClearScope, _ favorites: Bool) async
            -> ClipboardTally?
    var clear:
        @MainActor (ClipboardClearScope, _ favorites: Bool) async -> Bool
}

/// Clear History… (#4167 ▸ Settings): which items, how many they
/// are, and the one button that deletes them.
struct ClipboardClearSheet: View {
    enum Choice: CaseIterable, Hashable {
        case lastHour
        case today
        case todayAndYesterday
        case all
        case custom
    }

    /// What the count line says of the range picked.
    struct Count: Equatable {
        let scope: ClipboardClearScope
        let favorites: Bool
        let going: ClipboardTally
        /// Only favorites are in the range, and they stay.
        let onlyFavorites: Bool
    }

    let request: ClipboardClearRequest
    let doors: ClipboardClearDoors
    @Environment(\.dismiss) private var dismiss
    @State private var choice = Choice.all
    @State private var from: Date
    @State private var to: Date
    @State private var favorites = false
    @State private var count: Count?
    @State private var failed = false
    @State private var clearing = false

    init(request: ClipboardClearRequest, doors: ClipboardClearDoors) {
        self.request = request
        self.doors = doors
        _from = State(initialValue: request.from)
        _to = State(initialValue: request.to)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(ClipboardClearWords.title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            DropdownRow(
                label: ClipboardClearWords.range,
                spokenValue: ClipboardClearWords.choice(choice)
            ) {
                Picker("", selection: $choice) {
                    ForEach(Choice.allCases, id: \.self) {
                        Text(ClipboardClearWords.choice($0)).tag($0)
                    }
                }
            }
            if choice == .custom { days }
            Toggle(ClipboardClearWords.favorites, isOn: $favorites)
                .toggleStyle(.checkbox)
            Text(line)
                .foregroundStyle(SettingsTheme.ink2)
                .fixedSize(horizontal: false, vertical: true)
            if failed {
                Text(ClipboardClearWords.failed)
                    .fixedSize(horizontal: false, vertical: true)
            }
            buttons
        }
        .padding(20)
        .frame(width: 420)
        .disabled(clearing)
        .background { escape }
        .task(id: asked) { await recount() }
    }

    private var days: some View {
        HStack(spacing: 16) {
            DatePicker(
                ClipboardClearWords.from,
                selection: $from,
                in: ...to,
                displayedComponents: .date
            )
            DatePicker(
                ClipboardClearWords.to,
                selection: $to,
                in: from...,
                displayedComponents: .date
            )
        }
        .fixedSize()
    }

    private var buttons: some View {
        HStack {
            Spacer()
            // Return cancels: it must not delete.
            Button(L("spaces.delete_confirm.cancel", "Cancel")) { dismiss() }
                .keyboardShortcut(.defaultAction)
                .settingsActionButton()
            Button(role: .destructive) {
                Task { await clear() }
            } label: {
                Text(ClipboardClearWords.clear)
            }
            .settingsActionButton()
            .disabled((count?.going.count ?? 0) == 0)
        }
    }

    /// A button carries one shortcut, so Escape has its own.
    private var escape: some View {
        Button("") { dismiss() }
            .keyboardShortcut(.cancelAction)
            .opacity(0)
            .accessibilityHidden(true)
    }

    // MARK: Counting

    private struct Asked: Equatable {
        let range: ClipboardClearRange
        let favorites: Bool
    }

    private var asked: Asked { Asked(range: range, favorites: favorites) }

    private var range: ClipboardClearRange {
        switch choice {
        case .lastHour: .lastHour
        case .today: .today
        case .todayAndYesterday: .todayAndYesterday
        case .all: .all
        case .custom: .custom(from: from, to: to)
        }
    }

    private func recount() async {
        failed = false
        // The old count names another range: Clear waits for its own.
        count = nil
        count = await Self.count(range, favorites: favorites, doors: doors)
    }

    static func count(
        _ range: ClipboardClearRange,
        favorites: Bool,
        doors: ClipboardClearDoors
    ) async -> Count? {
        let scope = doors.scope(range)
        guard let going = await doors.tally(scope, favorites),
            !Task.isCancelled
        else { return nil }
        var only = false
        if going.count == 0, !favorites {
            only = (await doors.tally(scope, true)?.count ?? 0) > 0
        }
        guard !Task.isCancelled else { return nil }
        return Count(
            scope: scope,
            favorites: favorites,
            going: going,
            onlyFavorites: only
        )
    }

    private var line: String {
        // A space keeps the line's height while it counts.
        count.map(ClipboardClearWords.line) ?? " "
    }

    private func clear() async {
        guard let count, count.going.count > 0 else { return }
        clearing = true
        let done = await doors.clear(count.scope, count.favorites)
        clearing = false
        if done { dismiss() } else { failed = true }
    }
}

@MainActor
enum ClipboardClearWords {
    static var title: String {
        L("clipboard.clear.title", "Clear Clipboard History")
    }
    static var range: String { L("clipboard.clear.range", "Clear") }
    static var clear: String { L("clipboard.clear.confirm", "Clear") }
    static var from: String { L("clipboard.clear.from", "From") }
    static var to: String { L("clipboard.clear.to", "To") }
    static var favorites: String {
        L("clipboard.clear.favorites", "Also remove favorites")
    }
    static var failed: String {
        L(
            "clipboard.clear.failed",
            "KiwiDesk couldn't clear the history. Try again."
        )
    }

    static func choice(_ choice: ClipboardClearSheet.Choice) -> String {
        switch choice {
        case .lastHour: L("clipboard.clear.last_hour", "The Last Hour")
        case .today: L("clipboard.group.today", "Today")
        case .todayAndYesterday:
            L("clipboard.clear.two_days", "Today and Yesterday")
        case .all: L("clipboard.clear.all", "All History")
        case .custom: L("clipboard.clear.custom", "Custom…")
        }
    }

    static func line(_ count: ClipboardClearSheet.Count) -> String {
        if count.onlyFavorites {
            return L(
                "clipboard.clear.only_favorites",
                "Only favorites match, and they are kept."
            )
        }
        guard count.going.count > 0 else {
            return L("clipboard.clear.nothing", "No items to remove.")
        }
        return ClipboardQuestionWords.removing(count.going) + "\n"
            + L("clipboard.clear.final", "This can't be undone.")
    }
}
