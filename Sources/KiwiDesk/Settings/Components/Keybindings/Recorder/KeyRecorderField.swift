import AppKit
import KiwiDeskCore
import SwiftUI

/// Keybinding recorder capturing shortcuts into canonical combo
/// strings (#212, #33, #34). Requires a `RecorderCoordinator` in
/// the environment — rendering it outside `ShortcutsSection` is a
/// programmer error and will crash.
struct KeyRecorderField: View {
    /// VoiceOver's name for the field — the command it binds. The
    /// visible text is the COMBO, its value, so without this every
    /// row announced its value as its name (#812).
    let name: String
    let combo: String
    /// The conflict's tier AND its sentence, or nil where there
    /// is none (#1126). A `let` with no default on purpose: the
    /// memberwise init then REQUIRES it, so a new mount cannot
    /// render the old chrome by forgetting it.
    let reading: ConflictReading?
    let narrowing: SideNarrowing?
    /// KiwiDesk-collision check run before committing; nil commits
    /// unconditionally.
    var preflight: ((String) -> RecorderRejection?)? = nil
    /// Commits the combo into the draft; Save registers it.
    let onRecord: (String) -> Void
    let onClear: () -> Void
    /// Arms on arrival while empty — a key sequence's new key (#1871).
    var armsOnAppear = false
    /// A leading-aligned field's badge and sides menu, drawn after
    /// the clear button and only when used (#3649).
    var marksTrailing = false
    #if DEBUG
        /// A test's chord, committed on arrival as a recording is: a
        /// posted key event reaches every recorder in the process.
        var commitsOnAppear: String?
    #endif

    @EnvironmentObject var coordinator: RecorderCoordinator
    @Environment(\.hyperKeyIsOff) private var hyperKeyIsOff
    @Environment(\.recorderSides) var recorderSides
    @Environment(\.recorderConflictAnchor) var conflictAnchor
    @Environment(\.shortcutsSegment) var shownSegment
    @State private var fieldID = UUID()
    @State private var recorder = ChordRecorder()
    @State private var preview = ""
    /// A single modifier tap waiting out the gap (#1872).
    @State var pendingTap: KeyCombo?
    /// Set when a click-away cancelled recording — the button's own
    /// click lands right after the mouse monitor and must not
    /// immediately restart it.
    @State private var cancelledByClick: Date?
    /// A single tap this field just recorded (#3257), until its next
    /// edit; local state, no timer.
    @State var tapOnceNote: KeyCombo?
    /// The refused chord where no `ShortcutKeyRow` hosts the field:
    /// a standalone or test mount.
    @State var ownRejection: RecorderRejection?
    @Environment(\.recorderConflictSlot) var conflictSlot
    @Environment(\.recorderCaptionSlot) var captionSlot
    @State private var flashing = false
    @State var conflictPopoverShown = false

    var recording: Bool {
        coordinator.active == fieldID
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 6) {
                if !marksTrailing {
                    conflictBadge
                    sidesSlot
                }
                recordButton
                clearButton
                if marksTrailing { trailingMarks }
            }
            .alignmentGuide(.shortcutLine) { $0[VerticalAlignment.center] }
            if captionSlot == nil {
                RecorderCaptionLines(captions: captions)
            }
            if !wellLines.isEmpty {
                RecorderCaptionLines(captions: wellLines)
            }
            if conflictSlot == nil, let rejection = liveRejection {
                KeyRecorderRejectionRow.wired(
                    rejection,
                    coordinator: coordinator
                ) { self.rejection = nil }
            }
        }
        .publishesCaptions(captions, to: captionSlot)
        .onChange(of: coordinator.generation) { _, _ in
            tapOnceNote = nil
            rejection = nil
            recorder.stop()
            preview = ""
        }
        // The drawn offer is the re-checked one: its holder and its
        // Replace follow the bindings, and nil ends it (#34).
        .onChange(of: liveRejection) { _, _ in
            rejection = liveRejection
        }
        .onChange(of: combo) { _, now in keepTapOnceNote(now) }
        .onAppear {
            if armsOnAppear, combo.isEmpty { start() }
            #if DEBUG
                if let commitsOnAppear { commit(commitsOnAppear) }
            #endif
        }
        .onDisappear {
            stop()
            tapOnceNote = nil
        }
    }

    private var clearButton: some View {
        iconSlot {
            if !combo.isEmpty && !recording {
                Button {
                    tapOnceNote = nil
                    onClear()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(SettingsTheme.ink2)
                .iconButtonAffordance(
                    L(
                        "key_recorder.clear",
                        "Clear shortcut"
                    )
                )
            }
        }
    }

    /// The record button's well, its width included; the footprint
    /// draws it hidden, so a setting row lines up (#3160). The tint
    /// and chrome a caller adds paint and leave the width alone.
    /// `width` fixes the whole well, its label cut at the tail.
    static func recordWell(
        _ label: String,
        width: CGFloat? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(verbatim: label)
                .lineLimit(width == nil ? nil : 1)
                .frame(minWidth: width == nil ? labelMinWidth : 0)
                .frame(maxWidth: width == nil ? nil : .infinity)
                .monospaced()
        }
        .buttonStyle(.bordered)
        .controlSize(.regular)
        .frame(width: width)
        // A tight row squeezes the name, never the well, or the keys
        // leave their column (#4152); only a chord that did not
        // parse, shown raw, may be too long for that.
        .fixedSize(
            horizontal: width == nil && label.count <= rawLength,
            vertical: false
        )
    }

    /// Longer than any drawn chord or prompt.
    private static let rawLength = 24

    private var recordButton: some View {
        Self.recordWell(label, action: toggle)
            .tint(buttonTint)
            .foregroundStyle(buttonTint)
            .modifier(
                RecorderButtonChrome(
                    recording: recording,
                    dead: isDead,
                    flashing: flashing
                )
            )
            // Dim, never disable: re-recording is how a row leaves
            // Hyper (#1870, `keybindingRowStyle`'s rule).
            .opacity(hyperDormant ? 0.55 : 1)
            .help(helpText)
            .accessibilityHint(hint ?? "")
            .accessibilityLabel(name)
            // The cost is announced ONCE, by the badge beside this
            // button, before or after it (#1126, #3649) — a copy
            // here read the sentence on two adjacent VoiceOver stops.
            .accessibilityValue(spokenTap ?? SidedChordWords.label(label))
    }

    /// Why the row would not fire as drawn: a Hyper chord with no
    /// key, or a sided chord while sides are not told apart, which
    /// keeps full ink (#2601 ▸ Ruling).
    private var hint: String? {
        Self.rowHint(
            combo: combo,
            sidesOn: recorderSides != nil,
            recording: recording,
            hyperDormant: hyperDormant
        )
    }

    /// The hover text: a sided chord in words, then the hint or how
    /// recording works.
    private var helpText: String {
        let spoken =
            recording ? nil : spokenTap ?? SidedChordWords.spoken(label)
        return [spoken, hint ?? recordHelp]
            .compactMap { $0 }
            .joined(separator: "\n")
    }

    /// The row's tap in words; a single tap draws as a chip does,
    /// so only the combo can say it is one (#1872).
    private var spokenTap: String? {
        guard !recording, let parsed = KeyCombo.parse(combo) else {
            return nil
        }
        return ModifierTapWords.spoken(parsed)
    }

    /// A Hyper chord while no Hyper key is set: it cannot fire.
    private var hyperDormant: Bool {
        hyperKeyIsOff && !recording
            && KeyCombo.parse(combo)?.modifiers.contains(.hyper) == true
    }

    private var buttonTint: Color {
        flashing ? SettingsTheme.danger : SettingsTheme.ink
    }

    var label: String {
        if recording, let pendingTap {
            let drawn = ChordGlyphs.render(
                pendingTap,
                layoutChar: LayoutKeyGlyph.char
            )
            return drawn + " …"
        }
        if recording {
            return preview.isEmpty
                ? L("key_recorder.press_keys", "Press keys…")
                : preview
        }
        guard !combo.isEmpty else {
            return L("key_recorder.record", "Record")
        }
        // Display-only glyph mapping (#23): the stored combo stays
        // the canonical word form, so a parse failure just shows
        // the raw string.
        guard let parsed = KeyCombo.parse(combo) else {
            return combo
        }
        return ChordGlyphs.render(
            parsed,
            layoutChar: LayoutKeyGlyph.char
        )
    }

    // MARK: - Recording lifecycle

    private func toggle() {
        if let cancelled = cancelledByClick,
            Date().timeIntervalSince(cancelled) < 0.3
        {
            cancelledByClick = nil
            return
        }
        recording ? stop() : start()
    }

    private func start() {
        tapOnceNote = nil
        rejection = nil
        preview = ""
        pendingTap = nil
        let previewBinding = $preview
        coordinator.claim(fieldID) { [recorder] in
            recorder.stop()
            previewBinding.wrappedValue = ""
        }
        recorder.start(
            hyper: !hyperKeyIsOff,
            sides: recorderSides,
            taps: true,
            macOSChords: coordinator.takeMacOSChords,
            pendingTap: { tap in
                pendingTap = tap
            },
            preview: { display in
                preview = display
            },
            finish: { outcome in
                finish(outcome)
            }
        )
    }

    private func finish(_ outcome: ChordRecorder.Outcome) {
        preview = ""
        pendingTap = nil
        // Release coordinator before committing hotkey (#213).
        coordinator.release(fieldID)
        switch outcome {
        case .chord(let recorded):
            let note = tapOnceNote(for: recorded)
            if commit(recorded) { tapOnceNote = note }
        case .clickAway:
            cancelledByClick = Date()
        case .cancelled, .modifiers, .sourceKey:
            // `.modifiers` is the scroll recorder's and
            // `.sourceKey` the Hyper key's; this field records in
            // `.combo` mode.
            break
        }
    }

    private func stop() {
        recorder.stop()
        preview = ""
        pendingTap = nil
        coordinator.release(fieldID)
    }

    /// Validates preflight and commits recorded combo string (#34);
    /// false where a rejection stopped it.
    @discardableResult func commit(_ string: String) -> Bool {
        if let found = preflight?(string) {
            rejection = found
            flash()
            return false
        }
        onRecord(string)
        return true
    }

    private func flash() {
        flashing = true
        Task { @MainActor in
            try? await Task.sleep(
                nanoseconds: 500_000_000
            )
            flashing = false
        }
    }
}
