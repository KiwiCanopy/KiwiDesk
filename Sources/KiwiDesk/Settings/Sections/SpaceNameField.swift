import KiwiDeskCore
import SwiftUI

/// An editable Space or lineup name. Commits the rename on Return or when
/// focus leaves; reverts to the current name if the new one is
/// empty or already taken, so a bad edit never renames. The
/// field reports its draft's `SpaceNameNotice` through `onNotice`
/// for the row to draw, and speaks a refusal once when the
/// revert lands (#1623).
struct SpaceNameField: View {
    let name: String
    let row: NamedRow
    let isAvailable: (String) -> Bool
    let onRename: (String) -> Void
    let onNotice: (SpaceNameNotice?) -> Void
    /// The field's width; nil takes what the row leaves (a Space
    /// card, #2777).
    let width: CGFloat?

    @State private var draft: String
    @State private var announcement: DispatchWorkItem?
    @FocusState private var focused: Bool

    init(
        name: String,
        row: NamedRow = .space,
        isAvailable: @escaping (String) -> Bool,
        onRename: @escaping (String) -> Void,
        onNotice: @escaping (SpaceNameNotice?) -> Void,
        width: CGFloat? = 180
    ) {
        self.name = name
        self.row = row
        self.isAvailable = isAvailable
        self.onRename = onRename
        self.onNotice = onNotice
        self.width = width
        _draft = State(initialValue: name)
    }

    var body: some View {
        TextField("", text: $draft)
            .textFieldStyle(.roundedBorder)
            // Accessible label for the nameless field (#812).
            .accessibilityLabel(row.fieldName)
            .fontWeight(.medium)
            .frame(width: width, alignment: .leading)
            .frame(maxWidth: width == nil ? .infinity : nil)
            .commitsOnSave($focused, commit)
            .onChange(of: notice) { _, notice in onNotice(notice) }
            // A row removed mid-edit runs no `onChange`: retire
            // its caption here, or a later Space of the same id
            // inherits it.
            .onDisappear {
                onNotice(nil)
                announcement?.cancel()
            }
    }

    /// Derived per render, so it clears as the draft changes.
    private var notice: SpaceNameNotice? {
        focused ? notice(for: draft) : nil
    }

    private func notice(for draft: String) -> SpaceNameNotice? {
        SpaceNameNotice.of(
            draft: draft,
            name: name,
            row: row,
            isAvailable: isAvailable
        )
    }

    private func commit() {
        let target = row.stored(draft.trimmed)
        guard target != name else {
            draft = name
            return
        }
        if let refusal = notice(for: draft), refusal.isRefusal {
            draft = name
            announcement?.cancel()
            announcement = DelayedAnnouncement.schedule(
                refusal.sentence
            )
            return
        }
        guard !target.isEmpty else {
            draft = name
            return
        }
        onRename(target)
    }
}
