import CoreGraphics
import Foundation

/// Switches Desktops by pressing macOS's own "Switch to Desktop N"
/// shortcut once (#3931) — the route where macOS refuses the Desktop
/// bridge. macOS performs the whole switch, its slide included, so a
/// caller hides no origin and owes no Desktop cue.
///
/// One press at a time: macOS drops a switch pressed before the last
/// one arrived, so a later press waits for the landing, the newest
/// for its screen alone. A shortcut the user left off is on only while
/// its press is in flight; one the user turned on is never turned off.
@MainActor
final class DesktopKeyPress {
    /// One "Switch to Desktop N" row of System Settings.
    struct Shortcut: Equatable {
        var isOn: Bool
        var key: UInt16
        var flags: UInt32

        /// macOS's key code for a row with no key.
        static let noKey: UInt16 = 0xFFFF
    }

    enum Outcome: Equatable {
        case pressed
        /// macOS has no shortcut for a Desktop past `lastNumber`.
        case outOfRange
        /// The user cleared the row's keys.
        case noKeys
        /// A call was refused, or the symbols are absent.
        case unavailable
    }

    /// macOS names shortcuts for Desktops 1 to 16; the ids behind
    /// Desktop 16's belong to other shortcuts.
    static let lastNumber = 16

    /// How long a press stays in flight. A switch arrived 267–376 ms
    /// after its press, and a press before the arrival was dropped
    /// (2026-12-15, macOS 27.3).
    static let flight: TimeInterval = 0.5

    /// When anything timed on the switch may read it: a held press's
    /// wait, the arrival above, its slide and a margin.
    static let settle: Duration = .milliseconds(1700)

    /// Marks a posted event as KiwiDesk's, for the keyboard tap.
    nonisolated static let eventTag: Int64 = 0x4B69_7769_4465_736B

    var isAvailable: () -> Bool = { SkyLight.drivesSymbolicHotkeys }
    var read: (Int32) -> Shortcut? = { id in
        guard let isOn = SkyLight.symbolicHotkeyEnabled(id),
            let chord = SkyLight.symbolicHotkeyChord(id)
        else { return nil }
        return Shortcut(isOn: isOn, key: chord.key, flags: chord.flags)
    }
    var setOn: (Int32, Bool) -> Bool = {
        SkyLight.setSymbolicHotkey($0, enabled: $1)
    }
    var post: (Shortcut) -> Bool = { shortcut in
        let events = DesktopKeyPress.events(for: shortcut)
        events.forEach { $0.post(tap: .cghidEventTap) }
        return !events.isEmpty
    }
    var after: (TimeInterval, @escaping @MainActor () -> Void) -> Void =
        { delay, work in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                MainActor.assumeIsolated { work() }
            }
        }

    var readOwed: () -> Set<Int> = {
        let stored = UserDefaults.standard.array(
            forKey: DesktopKeyPress.owedKey
        )
        return Set(stored as? [Int] ?? [])
    }
    var writeOwed: (Set<Int>) -> Void = { owed in
        UserDefaults.standard.set(
            owed.isEmpty ? nil : owed.sorted(),
            forKey: DesktopKeyPress.owedKey
        )
    }
    /// Wired in `KiwiCore+Bootstrap`.
    var onLog: @MainActor (String) -> Void = CoreLog.write

    /// The defaults key the shortcuts owed turning off wait under:
    /// macOS keeps one on past the death of the process that turned
    /// it on (2026-12-15, macOS 27.3).
    nonisolated static let owedKey = "desktopKeyPress.owed"

    /// A press and the screen its Desktop is on.
    private struct Press: Equatable {
        var number: Int
        var screen: String
    }

    private var flying: Press?
    /// Presses waiting for the landing, one a screen, oldest first.
    private var held: [Press] = []
    /// Counts the posts, so a late landing is told from this one's.
    private var posts = 0
    /// The shortcuts KiwiDesk turned on and owes turning off, stored
    /// ahead of the turn-on.
    private var turnedOn: Set<Int> = [] {
        didSet { if turnedOn != oldValue { writeOwed(turnedOn) } }
    }

    /// The Desktop `screen` is on its way to, by a press in flight or
    /// one held behind it.
    func heading(on screen: String) -> Int? {
        let press = held.first { $0.screen == screen } ?? flying
        return press?.screen == screen ? press?.number : nil
    }

    /// Presses the shortcut of Desktop `number`, a Mission Control
    /// number, on `screen`, or holds it behind the press in flight. A
    /// Desktop the screen is already on its way to posts nothing.
    func press(_ number: Int, on screen: String) -> Outcome {
        guard isAvailable() else { return .unavailable }
        guard (1...Self.lastNumber).contains(number) else {
            return .outOfRange
        }
        guard heading(on: screen) != number else { return .pressed }
        guard let shortcut = read(Self.hotkeyID(number)) else {
            return .unavailable
        }
        guard shortcut.key != Shortcut.noKey else { return .noKeys }
        let press = Press(number: number, screen: screen)
        guard flying != nil else { return send(press, shortcut) }
        held.removeAll { $0.screen == screen }
        if press != flying { held.append(press) }
        return .pressed
    }

    private func send(_ press: Press, _ shortcut: Shortcut) -> Outcome {
        let number = press.number
        if !shortcut.isOn {
            turnedOn.insert(number)
            guard setOn(Self.hotkeyID(number), true) else {
                turnedOn.remove(number)
                return .unavailable
            }
        }
        guard post(shortcut) else {
            turnOff(number)
            return .unavailable
        }
        flying = press
        posts += 1
        let sent = posts
        after(Self.flight) { [weak self] in
            guard let self, self.flying != nil, self.posts == sent
            else { return }
            self.land(press)
        }
        return .pressed
    }

    private func land(_ press: Press) {
        flying = nil
        turnOff(press.number)
        while flying == nil, !held.isEmpty {
            let next = held.removeFirst()
            guard let shortcut = read(Self.hotkeyID(next.number)),
                shortcut.key != Shortcut.noKey,
                send(next, shortcut) == .pressed
            else {
                onLog("the held switch to Desktop \(next.number) failed")
                continue
            }
        }
    }

    /// Ends every press at once, for a stop.
    func landAll() {
        flying = nil
        held = []
        turnedOn.forEach(turnOff)
    }

    /// Turns off what a run that never stopped left on.
    func payOwed() {
        turnedOn.formUnion(readOwed())
        landAll()
    }

    /// A refused turn-off stays owed, for the next landing of that
    /// number, the stop or the next launch.
    private func turnOff(_ number: Int) {
        guard turnedOn.contains(number) else { return }
        guard setOn(Self.hotkeyID(number), false) else {
            onLog("macOS kept its Switch to Desktop \(number) shortcut on")
            return
        }
        turnedOn.remove(number)
    }

    /// "Switch to Desktop 1" is symbolic hotkey 118.
    nonisolated static func hotkeyID(_ number: Int) -> Int32 {
        Int32(117 + number)
    }

    /// Whether `event` is a press this type posted.
    nonisolated static func posted(_ event: CGEvent) -> Bool {
        event.getIntegerValueField(.eventSourceUserData) == eventTag
    }

    /// The key down and up of one press, empty where macOS makes no
    /// event. A private source, so modifiers the user still holds
    /// from their own shortcut do not join the press.
    static func events(for shortcut: Shortcut) -> [CGEvent] {
        let source = CGEventSource(stateID: .privateState)
        let events = [true, false].compactMap {
            CGEvent(
                keyboardEventSource: source,
                virtualKey: shortcut.key,
                keyDown: $0
            )
        }
        guard events.count == 2 else { return [] }
        for event in events {
            event.flags = CGEventFlags(
                rawValue: UInt64(shortcut.flags & 0xFF_0000)
            )
            event.setIntegerValueField(.eventSourceUserData, value: eventTag)
        }
        return events
    }
}
