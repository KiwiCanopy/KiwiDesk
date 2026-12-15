import CoreGraphics
import Foundation

/// Switches Desktops by pressing macOS's own "Switch to Desktop N"
/// shortcut once (#3931) — the route where macOS refuses the Desktop
/// bridge. macOS performs the whole switch, its slide included, so a
/// caller hides no origin and owes no Desktop cue.
///
/// A shortcut the user left off is on only while its press is in
/// flight; one the user turned on is never turned off.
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

    /// How long a press stays in flight. A switch arrived 271–332 ms
    /// after its press (2026-12-15, macOS 27.3).
    static let flight: TimeInterval = 0.5

    /// When anything timed on the switch may read it: the arrival
    /// above, its slide and a margin.
    static let settle: Duration = .milliseconds(1200)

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

    /// Each number in flight, with the press it last took.
    private var flights: [Int: Int] = [:]
    private var presses = 0
    /// The Desktop the last press asked for.
    private var latest: Int?
    /// The shortcuts KiwiDesk turned on and owes turning off, stored
    /// ahead of the turn-on.
    private var turnedOn: Set<Int> = [] {
        didSet { if turnedOn != oldValue { writeOwed(turnedOn) } }
    }

    /// The Desktop a press is on its way to.
    var heading: Int? {
        latest.flatMap { flights[$0] == nil ? nil : $0 }
    }

    /// Presses the shortcut of Desktop `number`, a Mission Control
    /// number. A repeat of the last press while it is in flight posts
    /// nothing: macOS is already on its way there.
    func press(_ number: Int) -> Outcome {
        guard isAvailable() else { return .unavailable }
        guard (1...Self.lastNumber).contains(number) else {
            return .outOfRange
        }
        guard heading != number else { return .pressed }
        let id = Self.hotkeyID(number)
        guard let shortcut = read(id) else { return .unavailable }
        guard shortcut.key != Shortcut.noKey else { return .noKeys }
        if !shortcut.isOn {
            turnedOn.insert(number)
            guard setOn(id, true) else {
                turnedOn.remove(number)
                return .unavailable
            }
        }
        presses += 1
        let flight = presses
        flights[number] = flight
        latest = number
        guard post(shortcut) else {
            land(number)
            return .unavailable
        }
        // A later press of the same Desktop keeps the shortcut on
        // for its own flight.
        after(Self.flight) { [weak self] in
            guard self?.flights[number] == flight else { return }
            self?.land(number)
        }
        return .pressed
    }

    /// Ends every press at once, for a stop.
    func landAll() {
        turnedOn.union(flights.keys).forEach(land)
    }

    /// Turns off what a run that never stopped left on.
    func payOwed() {
        turnedOn.formUnion(readOwed())
        landAll()
    }

    /// A refused turn-off stays owed, for the next landing of that
    /// number, the stop or the next launch.
    private func land(_ number: Int) {
        flights[number] = nil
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
