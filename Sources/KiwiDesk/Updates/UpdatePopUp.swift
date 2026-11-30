import SwiftUI

/// The update windows' pop-up (#3734): a native `.menu` picker on
/// the opaque card ground, named for VoiceOver and valued with its
/// choice (#812).
struct UpdatePopUp<Value: Hashable>: View {
    let label: String
    @Binding var selection: Value
    let options: [(title: String, value: Value)]

    var body: some View {
        Picker(label, selection: $selection) {
            ForEach(options, id: \.value) { option in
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
