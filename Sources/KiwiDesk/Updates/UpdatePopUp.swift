import SwiftUI

/// The update windows' pop-up (#3734): a native `.menu` picker on
/// the opaque card ground, named for VoiceOver and valued with its
/// choice (#812).
struct UpdatePopUp<Value: Hashable>: View {
    let label: String
    @Binding var selection: Value
    let options: [(title: String, value: Value)]
    /// A separator before the last option, which stands apart from
    /// the rest — the New Screen Setup window's Standard (#3644).
    var setsLastApart = false

    var body: some View {
        Picker(label, selection: $selection) {
            // The separator stands outside the ForEach, whose id would
            // otherwise tag it with the last option's value, so the
            // closed menu drew the line for that choice.
            ForEach(apart ? Array(options.dropLast()) : options, id: \.value) {
                Text($0.title).tag($0.value)
            }
            if apart, let last = options.last {
                Divider()
                Text(last.title).tag(last.value)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .neutralMenuLabel()
        .fixedSize()
        .accessibilityLabel(label)
        .accessibilityValue(title)
    }

    private var apart: Bool { setsLastApart && options.count > 1 }

    private var title: String {
        options.first { $0.value == selection }?.title ?? ""
    }
}
