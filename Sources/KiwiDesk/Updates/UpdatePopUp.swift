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
            ForEach(Array(options.enumerated()), id: \.element.value) {
                index,
                option in
                if setsLastApart, index > 0, index == options.count - 1 {
                    Divider()
                }
                Text(option.title).tag(option.value)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .neutralMenuLabel()
        .fixedSize()
        .accessibilityLabel(label)
        .accessibilityValue(title)
    }

    private var title: String {
        options.first { $0.value == selection }?.title ?? ""
    }
}
