import KiwiDeskCore
import SwiftUI

/// Numeric stepper row with direct text editing field
/// (`HelpButton`, #94, #275).
struct StepperRow: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    let suffix: String?
    /// Hide visual label while preserving accessibility labels (#275).
    let labelHidden: Bool
    /// Optional contextual help explanation (#94).
    let help: String?
    @State private var text: String
    @FocusState private var focused: Bool
    /// Parse and clamp on keystrokes rather than solely on
    /// blur/commit — for a row whose adjacent action reads `value`
    /// directly: clicking that action on macOS doesn't blur the
    /// field, so the action would use the last committed value
    /// while a newer number sits unread onscreen.
    let liveCommit: Bool
    /// A value outside `range` shows as an empty field rather than
    /// its digits — the Maximize Custom popover's cleared field
    /// (#3460). Off for every other row.
    let emptyOutsideRange: Bool

    init(
        label: String,
        value: Binding<Int>,
        in range: ClosedRange<Int>,
        step: Int = 1,
        suffix: String? = nil,
        labelHidden: Bool = false,
        help: String? = nil,
        liveCommit: Bool = false,
        emptyOutsideRange: Bool = false
    ) {
        assert(
            !(labelHidden && help != nil),
            "StepperRow drops help when labelHidden — carry "
                + "the help on the section header instead"
        )
        self.label = label
        self._value = value
        self.range = range
        self.step = step
        self.suffix = suffix
        self.labelHidden = labelHidden
        self.help = help
        self.liveCommit = liveCommit
        self.emptyOutsideRange = emptyOutsideRange
        self._text = State(
            initialValue: Self.shown(
                value.wrappedValue,
                in: range,
                empty: emptyOutsideRange
            )
        )
    }

    var body: some View {
        // `labelHidden` is fixed per row, so the branch never swaps
        // a live field's identity.
        Group {
            if labelHidden {
                controls
            } else {
                // Trails, and stacks below the row breakpoint, like
                // every compact control (#2439).
                SettingsRowShape(controlTrails: true) {
                    SettingsRowLabel(label: label, help: help)
                } control: {
                    controls
                }
            }
        }
        // Keep the field in step with arrow taps and external
        // changes.
        .onChange(of: value) { was, now in
            if FieldBuffer.follows(text, was: "\(was)", focused: focused) {
                text = "\(now)"
            }
        }
    }

    private var controls: some View {
        HStack {
            TextField("", text: $text)
                .labelsHidden()
                // The field is its own control beside the arrows,
                // and an empty title names it nothing — it said
                // only its digits (#812). Same name as the arrows;
                // its value is the text itself.
                .accessibilityLabel(label)
                .frame(width: 48)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .textFieldStyle(.roundedBorder)
                .commitsOnSave($focused, commit)
                // ↑/↓ in the field step as the arrows do.
                .onKeyPress(.upArrow) { step(by: step) }
                .onKeyPress(.downArrow) { step(by: -step) }
                .onChange(of: text) { _, now in
                    guard liveCommit, let parsed = Int(now)
                    else { return }
                    value = min(
                        max(parsed, range.lowerBound),
                        range.upperBound
                    )
                }
            if let suffix {
                // The unit keeps its width: in a row laid out at its
                // fitting width it was squeezed out first (#3062).
                Text(suffix)
                    .foregroundStyle(.secondary)
                    .dimsWhenDisabled()
                    .fixedSize()
            }
            Stepper(value: stepped, in: range, step: step) {}
                .labelsHidden()
                .controlSize(.large)
                .accessibilityLabel(label)
                .accessibilityValue(
                    shown.isEmpty
                        ? "" : suffix.map { "\(shown) \($0)" } ?? shown
                )
        }
    }

    /// The arrows' write: the value and the field's text together,
    /// since a focused field keeps its text through an outside
    /// change (#3062).
    private var stepped: Binding<Int> {
        Binding(
            get: { value },
            set: {
                value = $0
                text = "\($0)"
            }
        )
    }

    private func step(by delta: Int) -> KeyPress.Result {
        commit()
        stepped.wrappedValue = min(
            max(value + delta, range.lowerBound),
            range.upperBound
        )
        return .handled
    }

    /// Writes only an edit: a value stored past `range` (Lua, the
    /// CLI) survives the field losing focus (#4385).
    private func commit() {
        guard text != shown else { return }
        if let parsed = Int(text) {
            value = min(max(parsed, range.lowerBound), range.upperBound)
        }
        text = shown
    }

    private var shown: String {
        Self.shown(value, in: range, empty: emptyOutsideRange)
    }

    private static func shown(
        _ value: Int,
        in range: ClosedRange<Int>,
        empty: Bool
    ) -> String {
        empty && !range.contains(value) ? "" : "\(value)"
    }
}
