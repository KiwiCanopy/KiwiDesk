import SwiftUI

extension VerticalAlignment {
    private enum ShortcutLine: AlignmentID {
        static func defaultValue(in d: ViewDimensions) -> CGFloat {
            d[VerticalAlignment.center]
        }
    }

    /// The middle of a shortcut row's first line: the recorder's
    /// well, so text under the well grows the row downward and the
    /// title stays put (#3258 ▸ owner ruling).
    static let shortcutLine = VerticalAlignment(ShortcutLine.self)
}

private struct RecorderConflictSlotKey: EnvironmentKey {
    static var defaultValue: Binding<RecorderRejection?>? { nil }
}

extension EnvironmentValues {
    /// Where the recorder below puts its refused chord, set by the
    /// `ShortcutKeyRow` hosting it; nil draws the conflict row in
    /// the recorder's own column.
    var recorderConflictSlot: Binding<RecorderRejection?>? {
        get { self[RecorderConflictSlotKey.self] }
        set { self[RecorderConflictSlotKey.self] = newValue }
    }
}

/// A Shortcuts row that holds a key recorder: its controls on one
/// line aligned on the well, and the recorder's captions (#3553) and
/// a refused chord's conflict row as lines of their own under them,
/// across the row (#3258 ▸ owner ruling). The one door for such a
/// row (`ShortcutKeyRowSeamTests`).
struct ShortcutKeyRow<Content: View, Under: View>: View {
    let spacing: CGFloat?
    /// Where the lines under the first start: under its title.
    let textIndent: CGFloat
    /// Why the row does nothing: dims its line, never the captions or
    /// a refused chord, which the user has to read.
    let unavailable: String?
    let content: Content
    /// A control on a line of its own, above the captions, for a row
    /// whose first line has no width left for it (#4152).
    let under: Under
    @State private var conflict: RecorderRejection?
    @State private var captions: [RecorderCaption] = []

    init(
        spacing: CGFloat? = nil,
        textIndent: CGFloat = SettingsMetrics.shortcutTextIndent,
        unavailable: String? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder under: () -> Under
    ) {
        self.spacing = spacing
        self.textIndent = textIndent
        self.unavailable = unavailable
        self.content = content()
        self.under = under()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .shortcutLine, spacing: spacing) {
                content
            }
            .environment(\.recorderConflictSlot, $conflict)
            .environment(\.recorderCaptionSlot, $captions)
            .keybindingRowStyle(unavailable: unavailable)
            under
            if !captions.isEmpty {
                RecorderCaptionLines(captions: captions)
                    .padding(.leading, textIndent)
            }
            if let conflict {
                RecorderConflictLine(rejection: conflict) {
                    self.conflict = nil
                }
                .padding(.leading, textIndent)
            }
        }
    }
}

extension ShortcutKeyRow where Under == EmptyView {
    init(
        spacing: CGFloat? = nil,
        textIndent: CGFloat = SettingsMetrics.shortcutTextIndent,
        unavailable: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            spacing: spacing,
            textIndent: textIndent,
            unavailable: unavailable,
            content: content
        ) { EmptyView() }
    }

    #if DEBUG
        /// A row already holding a refused chord, for a test that
        /// cannot open the Sides menu: a tracked menu ends the test
        /// process.
        init(
            seeded conflict: RecorderRejection,
            @ViewBuilder content: () -> Content
        ) {
            self.init(content: content)
            _conflict = State(initialValue: conflict)
        }
    #endif
}

extension View {
    /// Aligns a multi-line title on its first line's middle, so it
    /// sits beside the well (`VerticalAlignment.shortcutLine`).
    func shortcutLineTitle() -> some View {
        alignmentGuide(.shortcutLine) { $0[VerticalAlignment.center] }
    }
}
