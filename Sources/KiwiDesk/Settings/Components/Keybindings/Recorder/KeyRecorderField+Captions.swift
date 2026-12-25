import KiwiDeskCore
import SwiftUI

/// The recorder's captions beside the well: why a row would not
/// fire as drawn, and what a single tap left (#3257).
extension KeyRecorderField {
    static func rowHint(
        combo: String,
        sidesOn: Bool,
        recording: Bool,
        hyperDormant: Bool
    ) -> String? {
        if hyperDormant { return ShortcutBaseWords.dormantHint }
        if !sidesOn, !recording, let parsed = KeyCombo.parse(combo),
            parsed.modifiers.isSided, !parsed.isTap
        {
            return ModifierSidesWords.eitherSideHint
        }
        return nil
    }

    /// The note a recording leaves (#3257): a single tap, which the
    /// recorder commits only once its gap ran out, never a chord or
    /// a double tap, nor on a row that already held a single tap.
    /// The pending tap is cleared before the outcome arrives, so the
    /// recorded combo is the one input.
    func tapOnceNote(for recorded: String) -> KeyCombo? {
        Self.tapOnceNote(for: recorded, held: combo)
    }

    static func tapOnceNote(for recorded: String, held: String) -> KeyCombo? {
        guard let tap = KeyCombo.parse(recorded), tap.tapCount == 1,
            KeyCombo.parse(held)?.tapCount != 1
        else { return nil }
        return tap
    }

    /// An outside change of the value — a reload, a Replace — ends the
    /// note; the field's own commit keeps it.
    func keepTapOnceNote(_ now: String) {
        if !Self.keepsTapOnceNote(tapOnceNote, now: now) {
            tapOnceNote = nil
        }
    }

    /// Whether `note` survives the value becoming `now`: only the
    /// field's own commit of that tap keeps it.
    static func keepsTapOnceNote(_ note: KeyCombo?, now: String) -> Bool {
        guard let note else { return true }
        return KeyCombo.parse(now) == note
    }

    /// The lines under the row, in order (#3553): the hosting
    /// `ShortcutKeyRow` draws them across its width.
    var captions: [RecorderCaption] {
        [deadLine, narrowingLine, tapOnceLine].compactMap { $0 }
    }

    /// The tap gap's hint stays under the well the user is watching:
    /// short in every catalog, and up for 0.3 s at most.
    var wellLines: [RecorderCaption] {
        tapAgainLine.map { [$0] } ?? []
    }

    private var tapAgainLine: RecorderCaption? {
        guard recording, let pendingTap,
            let hint = ModifierTapWords.tapAgain(
                pendingTap,
                sidesKept: recorderSides != nil
            )
        else { return nil }
        return .tapAgain(hint)
    }

    private var tapOnceLine: RecorderCaption? {
        guard !recording, let note = tapOnceNote,
            let words = ModifierTapWords.tapOnceRecorded(
                note,
                sidesKept: recorderSides != nil
            )
        else { return nil }
        return .tapOnce(drawn: words.drawn, spoken: words.spoken)
    }
}
