import CoreGraphics
import KiwiDeskCore

/// The scroll gestures' diff rows and value words (#1656), in the
/// Mouse & trackpad rows' own labels.
extension SettingsValueReadout {
    static func scrollGestureRows(
        _ key: ShortcutsKey,
        old: GuiConfig,
        new: GuiConfig
    ) -> [SettingsDiffRow] {
        guard let field = ScrollGestureWords.field(of: key) else {
            return []
        }
        let before = field.value(in: old.scrollGesture)
        let after = field.value(in: new.scrollGesture)
        return [
            .change(
                .shortcuts(key),
                label: ScrollGestureWords.label(field),
                old: ScrollGestureWords.value(before),
                new: ScrollGestureWords.value(after),
                subject: ReachSubject(family: .scroll, key: field.rawValue)
            )
        ]
    }
}

/// What a scroll-gesture row is called and how its value reads —
/// one home for the diff pill, the "Applies to" checklist and the
/// rows' spoken names.
@MainActor
enum ScrollGestureWords {
    /// The census key's field.
    static func field(of key: ShortcutsKey) -> ScrollGestureField? {
        switch key {
        case .scrollLongSwipes: .longSwipes
        case .scrollNaturalTrackpad: .naturalTrackpad
        case .scrollNaturalMouse: .naturalMouse
        default: nil
        }
    }

    static var pan: String {
        L("shortcuts.gestures.scroll.pan", "Scroll through windows")
    }

    static var longSwipes: String {
        L(
            "shortcuts.gestures.scroll.long_swipes",
            "Long two-finger swipes move focus further"
        )
    }

    /// The `step_length` row's name, and its diff row's.
    static var stepLength: String {
        L("shortcuts.gestures.scroll.step_length", "Step length")
    }

    /// The Step length slider's two ends.
    static var stepShort: String {
        L("shortcuts.gestures.scroll.step_length.short", "Short")
    }

    static var stepLong: String {
        L("shortcuts.gestures.scroll.step_length.long", "Long")
    }

    /// What VoiceOver reads for a step length: its place against
    /// the default, the slider carrying no number.
    static func stepSpoken(_ mm: Double) -> String {
        let base = ScrollGestureBase.defaults.stepLength
        if abs(mm - base) < 0.05 {
            return L(
                "shortcuts.gestures.scroll.step_length.default",
                "Default"
            )
        }
        return mm < base
            ? L("shortcuts.gestures.scroll.step_length.shorter", "Shorter")
            : L("shortcuts.gestures.scroll.step_length.longer", "Longer")
    }

    static var trackpad: String {
        L("shortcuts.gestures.scroll.trackpad", "Trackpad")
    }

    static var mouse: String {
        L("shortcuts.gestures.scroll.mouse", "Mouse")
    }

    /// Apple's own toggle name (TrackpadExtension ▸
    /// `GNAME_SCROLL_NEW`), verbatim per locale.
    static var natural: String {
        L("shortcuts.gestures.scroll.natural", "Natural scrolling")
    }

    /// One Natural scrolling choice: macOS's, or pinned.
    static func natural(_ value: NaturalScrolling) -> String {
        switch value {
        case .system:
            L("shortcuts.gestures.scroll.natural_system", "System")
        case .on: SettingsValueReadout.onOff(true)
        case .off: SettingsValueReadout.onOff(false)
        }
    }

    /// Apple's subtitle under it (`GNAME_SCROLL_LABEL`).
    static var naturalCaption: String {
        L(
            "shortcuts.gestures.scroll.natural_caption",
            "Content tracks finger movement"
        )
    }

    /// A row's label as the diff and the checklist name it.
    static func label(_ field: ScrollGestureField) -> String {
        switch field {
        case .longSwipes: longSwipes
        case .naturalTrackpad:
            SettingsValueReadout.instanceLabel(natural, trackpad)
        case .naturalMouse:
            SettingsValueReadout.instanceLabel(natural, mouse)
        }
    }

    /// A value in words: On/Off or a Natural scrolling choice.
    static func value(_ value: ScrollGestureValue) -> String {
        switch value {
        case .flag(let on): SettingsValueReadout.onOff(on)
        case .natural(let natural): ScrollGestureWords.natural(natural)
        }
    }
}
