import Carbon.HIToolbox
import Foundation

/// The chords macOS answers ahead of a Carbon hotkey that an
/// ordinary shortcut row still gets (#3136): ⌘⇥, ⇧⌘⇥ and ⌘Space.
/// A row on one rides the keyboard tap, whose swallow comes first;
/// nothing here is taken while no row asks for it. Measured with
/// real presses (`docs/design-decisions.md` ▸ #3136); a chord joins
/// only once it is measured so.
enum MacOSChords {
    static let switcher = KeyCombo(
        keyCode: UInt32(kVK_Tab),
        modifiers: .command
    )
    /// The switcher's backward step.
    static let switcherBack = KeyCombo(
        keyCode: UInt32(kVK_Tab),
        modifiers: [.command, .shift]
    )
    static let spotlight = KeyCombo(
        keyCode: UInt32(kVK_Space),
        modifiers: .command
    )

    /// System Settings, whose bundle kept its old name.
    static let systemSettings = "com.apple.systempreferences"

    static let all: Set<KeyCombo> = [switcher, switcherBack, spotlight]

    /// Every chord with each way of holding its sides, so a press
    /// the tap takes still says which key was down (#2601).
    static let sidedForms: [KeyCombo] = all.flatMap { chord in
        ModifierKind.allCases
            .filter { chord.modifiers.contains($0.plain) }
            .reduce([chord]) { forms, kind in
                forms.flatMap { form in
                    [form]
                        + ModifierSide.allCases.map {
                            KeyCombo(
                                keyCode: form.keyCode,
                                modifiers: form.modifiers
                                    .union(.side($0, of: kind))
                            )
                        }
                }
            }
    }
}

/// What the manager holds for `MacOSChords` beside the layer's rows.
struct MacOSChordState {
    /// Management is not running, before its first start too:
    /// macOS has its chords.
    var yielded = true
    /// Whether Spotlight answered ⌘Space at the last `activate`.
    var spotlightAnswers: Bool?
    /// Told when System Settings leaves the front.
    var settingsWatch: AppLeftFrontWatch?
    /// KiwiHub's back key while its Windows side is key, where
    /// macOS would answer it first.
    var back: KeyCombo?
    /// The armed shortcut recorder, handed each chord pressed.
    var recorder: (@MainActor (KeyCombo) -> Void)?
    /// The chord each recording row's id stands for.
    var recording: [UInt32: KeyCombo] = [:]
}
