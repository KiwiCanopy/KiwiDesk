import KiwiDeskCore
import SwiftUI

/// Reusable popover for naming and renaming operations (#375).
/// It OWNS the name it edits: seeding parent `@State` in the tick
/// that presents left the confirm disabled against a stale
/// capture (#843), and the item's fresh id per presentation is
/// what keeps this `@State` fresh — a reused name turns Save into
/// a silent overwrite (code review 2026-08-12). The validity rule
/// stays the CALLER's; this view never re-derives it.
struct NameEditPopover: View {
    let seed: String
    /// Placeholder and accessibility label (#812).
    let placeholder: String
    let confirmLabel: (String) -> String
    let isValid: (String) -> Bool
    let notice: (String) -> String?
    /// Why the typed name is refused, drawn in the danger ink.
    let problem: (String) -> String?
    let onConfirm: (String) -> Void
    let width: CGFloat
    @State private var name: String

    init(
        seed: String,
        placeholder: String,
        width: CGFloat = 220,
        confirmLabel: @escaping (String) -> String,
        isValid: @escaping (String) -> Bool,
        notice: @escaping (String) -> String? = { _ in nil },
        problem: @escaping (String) -> String? = { _ in nil },
        onConfirm: @escaping (String) -> Void
    ) {
        self.seed = seed
        self.placeholder = placeholder
        self.width = width
        self.confirmLabel = confirmLabel
        self.isValid = isValid
        self.notice = notice
        self.problem = problem
        self.onConfirm = onConfirm
        _name = State(initialValue: seed)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField(placeholder, text: $name)
                .textFieldStyle(.roundedBorder)
                .frame(width: width)
                .onSubmit(confirm)
            if let notice = notice(name) {
                Text(notice)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                    .frame(width: width, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let problem = problem(name) {
                Text(problem)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.danger)
                    .frame(width: width, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                // SYSTEM prominent style pending its own
                // adoption: #843's reason expired with #1198,
                // but moving this one overturns a class ruling
                // in `docs/ui-patterns.md`.
                Button(confirmLabel(name), action: confirm)
                    .buttonStyle(.borderedProminent)
                    .disabled(!isValid(name))
            }
        }
        .padding(12)
    }

    private func confirm() {
        guard isValid(name) else { return }
        onConfirm(name)
    }
}

/// Request state for presenting a `NameEditPopover` via `.popover(item:)`
/// (#843).
struct NameEditRequest: Identifiable, Equatable {
    let id: UUID
    let seed: String
    let subject: String?
    /// Said under the field: what the act before the edit could not
    /// do (#3925).
    let note: String?

    init(seed: String, subject: String? = nil, note: String? = nil) {
        self.id = UUID()
        self.seed = seed
        self.subject = subject
        self.note = note
    }
}
