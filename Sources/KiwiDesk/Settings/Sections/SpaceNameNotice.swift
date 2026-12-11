import KiwiDeskCore
import SwiftUI

/// What a name field names, which its words follow: a Space, or a
/// lineup, named as a Space is (#3821 ruling 4).
enum NamedRow {
    case space
    case lineup

    /// The field's VoiceOver name: the diff row's own key, so one
    /// string cannot disagree with itself.
    @MainActor var fieldName: String {
        switch self {
        case .space: L("diff.label.space_name", "Space name")
        case .lineup: L("diff.label.lineup_name", "Lineup name")
        }
    }

    /// The id a typed name stands for: a Space's number is stored
    /// plain, a lineup's name exactly as typed.
    func stored(_ name: String) -> String {
        switch self {
        case .space: SpaceID(name).raw
        case .lineup: name
        }
    }
}

/// What a name field's draft earns while focused (#1623): a
/// refusal for a name another row holds, a hint for an empty
/// one. Derived from the draft, never stored by the field.
enum SpaceNameNotice: Equatable {
    case taken(String, NamedRow = .space)
    case empty(keeping: String)

    static func of(
        draft: String,
        name: String,
        row: NamedRow = .space,
        isAvailable: (String) -> Bool
    ) -> SpaceNameNotice? {
        let target = row.stored(draft.trimmed)
        if target.isEmpty { return .empty(keeping: name) }
        guard target != name, !isAvailable(target) else {
            return nil
        }
        return .taken(target, row)
    }

    @MainActor var sentence: String {
        switch self {
        case .taken(let name, .lineup):
            L(
                "lineups.rename.taken",
                "A lineup named “%1$@” already exists.",
                name
            )
        case .taken(let name, .space):
            L(
                "spaces.rename.taken",
                "A Space named “%1$@” already exists.",
                name
            )
        case .empty(let name):
            L(
                "spaces.rename.empty",
                "Type a name, or it goes back to “%1$@”.",
                name
            )
        }
    }

    /// Only a refusal is spoken on the revert; the empty hint
    /// describes the revert itself.
    var isRefusal: Bool {
        if case .taken = self { return true }
        return false
    }
}

/// The caption a row draws under itself for its field's notice:
/// `danger` with a shape cue beside the text (WCAG 1.4.1).
struct SpaceNameNoticeCaption: View {
    let notice: SpaceNameNotice

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: "exclamationmark.triangle.fill")
                .accessibilityHidden(true)
            Text(notice.sentence)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption)
        .foregroundStyle(SettingsTheme.danger)
    }
}
