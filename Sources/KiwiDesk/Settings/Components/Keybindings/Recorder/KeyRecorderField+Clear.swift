import KiwiDeskCore
import SwiftUI

/// The recorder's ×. Clearing a shortcut other profiles share asks
/// where it goes, as the trash does (#1393, #4382).
extension KeyRecorderField {
    var clearButton: some View {
        iconSlot {
            if !combo.isEmpty && !recording {
                Button {
                    if sharedFrom() != nil {
                        confirmingClear = true
                    } else {
                        clear(.everywhere)
                    }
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
        .confirmationDialog(
            L(
                "shortcuts.clear_shared.title",
                "Other profiles use this shortcut too."
            ),
            isPresented: $confirmingClear
        ) {
            // Read only while asked, never in every row's render.
            if confirmingClear, let reading = sharedFrom() {
                Button(RuleReachWords.removeHere(reading)) { clear(.here) }
                Button(RuleReachWords.removeEverywhere(reading)) {
                    clear(.everywhere)
                }
            }
        }
    }

    private func clear(_ removal: RuleRemoval) {
        tapOnceNote = nil
        onClear(removal)
    }
}
