import AppKit
import KiwiDeskCore
import SwiftUI

/// The columns one gesture card's rows share (#4152 ▸ lane 5, the
/// gesture list): the lead holds a gesture's symbol and short word,
/// or a direction's arrow and name, so every action starts at one x.
/// `word` is nil where the card draws symbols alone.
struct GestureRowColumns: Equatable {
    var word: CGFloat?
    /// The profile button's column, 0 where the page offers none.
    var reach: CGFloat = 0

    /// From the symbol's leading edge to the lead's trailing edge.
    var lead: CGFloat {
        let text =
            word.map { $0 + GestureListRow.columnGap + Self.wordGap } ?? 0
        return GestureIcon.width + text + Self.chevronGap
            + Self.chevrons
    }

    /// Air after the widest word, so it and the action never read
    /// as one phrase.
    static let wordGap: CGFloat = 6
    static let chevronGap: CGFloat = 4
    static let chevrons: CGFloat = 10
    /// The profile button alone, and with its ⚠.
    static let reachIcon: CGFloat = 28
    static let reachWarned: CGFloat = 46

    /// The column over rows wearing `readings`: wide while any warns.
    @MainActor
    static func reach(_ readings: [RuleReachReading?]) -> CGFloat {
        readings.contains { $0.flatMap(RuleReachWords.differing) != nil }
            ? reachWarned : reachIcon
    }
}

/// What a card's rows need, from which its columns follow: the one
/// decision per card between words and symbols alone. It reads the
/// rows the card holds, open or shut, so opening one never flips it.
struct GestureRowFit: Equatable {
    /// The widest gesture word or direction name.
    var word: CGFloat
    /// The widest action, its chevrons and an app's icon included.
    var action: CGFloat
    var reach: CGFloat
    var recorder: CGFloat

    /// The columns for a card interior of `width`; words until a
    /// width is known.
    func columns(in width: CGFloat?) -> GestureRowColumns {
        var columns = GestureRowColumns(
            word: word,
            reach: reach
        )
        if let width, actionRoom(columns, in: width) < action {
            columns.word = nil
        }
        return columns
    }

    /// What `columns` leave an action in a card interior of `width`.
    func actionRoom(
        _ columns: GestureRowColumns,
        in width: CGFloat
    ) -> CGFloat {
        let gap = GestureListRow.rowGap
        let reach = reach > 0 ? reach + gap : 0
        let leading =
            GestureListRow.disclosureWidth + GestureListRow.columnGap
            + columns.lead + gap
        let trailing =
            gap + reach + recorder + KeyRecorderField.iconSlotWidth
            + GestureChordRecorder.clearGap + gap
            + AppRuleDeleteButton.columnWidth
        return width - leading - trailing
    }
}

@MainActor
extension GestureRowFit {
    /// The fit for a card whose rows show `names` and `faces`.
    init(
        names: [String],
        faces: [SequencePickFace],
        catalog: SequenceActionCatalog,
        reach: CGFloat
    ) {
        self.word = names.map { Self.width($0) }.max() ?? 0
        self.action =
            faces.map { face in
                Self.width(face.title(in: catalog)) + Self.chrome(face.kind)
            }
            .max() ?? 0
        self.reach = reach
        self.recorder = GestureChordRecorder.wellWidth
    }

    /// What a trigger draws beside its title: the user's own Lua a
    /// dashed capsule, any other its chevrons, an app its icon too.
    static func chrome(_ kind: KeyBinding.Kind) -> CGFloat {
        let chevrons =
            GestureRowColumns.chevronGap + GestureRowColumns.chevrons
        return switch kind {
        case .custom: 2 * ButtonChipStyle.metrics(for: .regular).horizontal
        case .application: chevrons + 16 + GestureRowColumns.chevronGap
        default: chevrons
        }
    }

    /// `text`'s drawn width in the row's font, rounded up.
    static func width(
        _ text: String,
        font: NSFont = .systemFont(ofSize: NSFont.systemFontSize)
    ) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font])
            .width.rounded(.up)
    }
}

private struct GestureRowColumnsKey: EnvironmentKey {
    static let defaultValue = GestureRowColumns(word: 110)
}

extension EnvironmentValues {
    /// The card's columns, which `GestureColumnsHost` sets.
    var gestureColumns: GestureRowColumns {
        get { self[GestureRowColumnsKey.self] }
        set { self[GestureRowColumnsKey.self] = newValue }
    }
}

/// Reads the card's width and hands its rows their columns, so a
/// resize re-reads the columns alone.
struct GestureColumnsHost<Content: View>: View {
    let fit: GestureRowFit
    @ViewBuilder let content: Content
    @State private var width: CGFloat?

    var body: some View {
        content
            .environment(\.gestureColumns, fit.columns(in: width))
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: {
                width = $0
            }
    }
}
