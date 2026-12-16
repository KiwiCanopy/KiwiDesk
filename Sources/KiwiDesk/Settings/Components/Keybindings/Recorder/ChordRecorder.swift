import AppKit
import KiwiDeskCore

/// Key combination recording engine: snap-in on key-down (#212,
/// replacing #68's lock-on-full-release machine). Bare Escape
/// cancels but Escape WITH modifiers records — ⌃Escape is a
/// valid hotkey; any click cancels (the field absorbs it); app
/// deactivation cancels too, since the keys then go to another app
/// (`ChordRecorderTests`). In `.modifiers`
/// mode (a scroll gesture's chord, #1656) keys are ignored and the
/// largest modifier set held at once commits when all are released,
/// Hyper among them while it is on (#3407).
/// In `.sourceKey` mode (the Hyper key, #1870) the first physical
/// key pressed commits, a modifier by its own sided key code.
/// With Hyper on, `.combo` mode reads the remapped key's F18 as
/// the `hyper` modifier while it is held (#1870); with sides handed
/// in, it records the side each modifier was pressed on (#2601).
@MainActor
final class ChordRecorder {
    enum Outcome {
        /// A non-modifier key was pressed — the combo locks.
        case chord(String)
        /// `.modifiers` mode: every modifier was released.
        case modifiers(ScrollChord)
        /// `.sourceKey` mode: the key code pressed, a modifier's
        /// carrying its side (Right ⌘ 54, Left ⌘ 55).
        case sourceKey(UInt16)
        /// Bare Escape or app deactivation.
        case cancelled
        /// A mouse click ended the recording.
        case clickAway
    }

    enum Mode {
        /// A key plus modifiers, locked on the key.
        case combo
        /// Modifiers alone, locked on the last release.
        case modifiers
        /// One physical key, locked on its press.
        case sourceKey
    }

    enum EventKind {
        case keyDown
        case keyUp
        case flagsChanged
    }

    private var keyMonitor: Any?
    private var mouseMonitor: Any?
    private var releaseMonitor: Any?
    private var releaseTimeout: Task<Void, Never>?
    private var deactivation: (any NSObjectProtocol)?
    /// Takes and lets go of the chords macOS answers first (#3136).
    private var takeMacOSChords: TakeMacOSChords = { _ in }
    /// A chord the keyboard tap took, until ⌘ is let go (#3136).
    var waitingChord: String?
    var commandHeld: () -> Bool = {
        NSEvent.modifierFlags.contains(.command)
    }
    var suppressedKeyUps: Set<UInt16> = []
    private(set) var mode = Mode.combo
    /// `.modifiers` mode: the largest set held so far.
    private var heldMost: ScrollChord = []
    /// `.combo` and `.modifiers` mode: whether F18 is the Hyper
    /// key, and held.
    private var hyperOn = false
    private(set) var hyperHeld = false
    /// `.combo` mode: what a press keeps of a side, nil for none.
    private(set) var sides: RecorderSides?
    /// `.combo` mode with taps on: the one tap rule (#1872), and
    /// the wait a single tap commits after.
    var tapDetector: ModifierTapDetector?
    var tapWait: Task<Void, Never>?
    /// The single tap waiting out the gap, nil once it is not.
    var onPendingTap: (KeyCombo?) -> Void = { _ in }
    var onPreview: (String) -> Void = { _ in }
    var onFinish: (Outcome) -> Void = { _ in }
    var isSuppressingKeyUp: Bool { releaseMonitor != nil }

    /// Installs event monitors for keyboard and click-away cancellation.
    func start(
        mode: Mode = .combo,
        hyper: Bool = false,
        sides: RecorderSides? = nil,
        taps: Bool = false,
        macOSChords: @escaping TakeMacOSChords = { _ in },
        pendingTap: @escaping (KeyCombo?) -> Void = { _ in },
        preview: @escaping (String) -> Void,
        finish: @escaping (Outcome) -> Void
    ) {
        stop()
        self.mode = mode
        tapDetector = taps && mode == .combo ? ModifierTapDetector() : nil
        onPendingTap = pendingTap
        heldMost = []
        hyperOn = hyper
        hyperHeld = false
        self.sides = sides
        onPreview = preview
        onFinish = finish
        takeMacOSChords = macOSChords
        takeMacOSChords { [weak self] in self?.heard($0) }
        keyMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .keyUp, .flagsChanged]
        ) { [weak self] event in
            // A nil self must never swallow the app's keys — the
            // leaked monitor would eat every keystroke.
            guard let self else { return event }
            let kind: EventKind =
                switch event.type {
                case .keyDown: .keyDown
                case .keyUp: .keyUp
                default: .flagsChanged
                }
            let swallow = self.handle(
                kind,
                keyCode: event.keyCode,
                flags: event.modifierFlags,
                time: event.timestamp
            )
            return swallow ? nil : event
        }
        mouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            self?.finish(.clickAway)
            return event
        }
        deactivation = NotificationCenter.default.addObserver(
            forName: NSApplication
                .didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.finish(.cancelled)
            }
        }
    }

    func stop() {
        stopCapture()
        beginReleaseSuppression()
        onPreview = { _ in }
        onFinish = { _ in }
    }

    private func stopCapture() {
        endTaps()
        waitingChord = nil
        takeMacOSChords(nil)
        takeMacOSChords = { _ in }
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
        keyMonitor = nil
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
        }
        mouseMonitor = nil
        if let deactivation {
            NotificationCenter.default.removeObserver(
                deactivation
            )
        }
        deactivation = nil
    }

    func finish(_ outcome: Outcome) {
        let callback = onFinish
        stopCapture()
        onPreview = { _ in }
        onFinish = { _ in }
        beginReleaseSuppression()
        callback(outcome)
    }

    /// State machine processing key events (`ChordRecorderTests`).
    @discardableResult
    func handle(
        _ kind: EventKind,
        keyCode: UInt16,
        flags: NSEvent.ModifierFlags,
        time: TimeInterval = 0
    ) -> Bool {
        switch kind {
        case .keyDown:
            feedTap(.key)
            let held = flags.intersection([
                .command, .option, .control, .shift,
            ])
            suppressedKeyUps.insert(keyCode)
            if mode != .sourceKey, hyperOn, keyCode == Self.hyperCode {
                hyperHeld = true
                if mode == .modifiers {
                    _ = modifiersChanged(flags)
                } else if waitingChord == nil {
                    onPreview(previewSymbols(flags))
                }
                return true
            }
            if keyCode == 53, held.isEmpty, !hyperHeld {
                finish(.cancelled)
                return true
            }
            if mode == .sourceKey {
                finish(.sourceKey(keyCode))
                return true
            }
            guard mode == .combo else { return true }
            guard
                let combo = Self.combo(
                    keyCode: keyCode,
                    flags: flags,
                    hyper: hyperHeld,
                    sides: sides
                )
            else {
                return true
            }
            finish(.chord(combo))
            return true
        case .keyUp:
            // Only releases paired with swallowed keyDowns are
            // ours — a key held before recording still passes to
            // its original responder.
            if keyCode == Self.hyperCode, hyperHeld {
                hyperHeld = false
                if mode == .modifiers {
                    let swallow = consumeSuppressedKeyUp(keyCode)
                    _ = modifiersChanged(flags)
                    return swallow
                }
                if waitingChord == nil { onPreview(previewSymbols(flags)) }
            }
            return consumeSuppressedKeyUp(keyCode)
        case .flagsChanged:
            if mode == .sourceKey {
                // A modifier's press, never its release: its OWN
                // side's device bit is down — the shared `.command`
                // flag stays set while the other side is held.
                guard let mask = Self.sideMask[keyCode],
                    mask == 0 || flags.rawValue & mask != 0
                else { return true }
                finish(.sourceKey(keyCode))
                return true
            }
            guard mode == .modifiers else {
                if recordsWaitingChord(flags) { return false }
                onPreview(previewSymbols(flags))
                feedTap(.flags(Self.held(flags), at: time))
                return false
            }
            return modifiersChanged(flags)
        }
    }

    /// `.modifiers` mode: tracks the largest set, previews what is
    /// held, and commits once nothing is.
    private func modifiersChanged(_ flags: NSEvent.ModifierFlags) -> Bool {
        var held = Self.scrollChord(flags)
        if hyperHeld { held.insert(.hyper) }
        if held.rawValue.nonzeroBitCount > heldMost.rawValue.nonzeroBitCount {
            heldMost = held
        }
        guard held.isEmpty else {
            onPreview(ScrollChordGlyphs.text(held))
            return false
        }
        if !heldMost.isEmpty {
            finish(.modifiers(heldMost))
        }
        return false
    }

    /// The key code the Hyper key arrives as (`HyperKeyRemap`).
    static let hyperCode = HyperSourceKey.trigger.keyCode

    private func previewSymbols(_ flags: NSEvent.ModifierFlags) -> String {
        Self.preview(flags, hyper: hyperHeld, sides: sides)
    }

    /// Suppresses trailing key-up events following recording completion.
    private func beginReleaseSuppression() {
        guard !suppressedKeyUps.isEmpty else { return }
        if let releaseMonitor {
            NSEvent.removeMonitor(releaseMonitor)
        }
        releaseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: .keyUp
        ) { [self] event in
            consumeSuppressedKeyUp(event.keyCode) ? nil : event
        }
        releaseTimeout?.cancel()
        releaseTimeout = Task { @MainActor [self] in
            try? await Task.sleep(
                nanoseconds: 2_000_000_000
            )
            guard !Task.isCancelled else { return }
            clearReleaseSuppression()
        }
    }

    private func consumeSuppressedKeyUp(
        _ keyCode: UInt16
    ) -> Bool {
        guard suppressedKeyUps.remove(keyCode) != nil else {
            return false
        }
        if suppressedKeyUps.isEmpty {
            clearReleaseSuppression()
        }
        return true
    }

    private func clearReleaseSuppression() {
        if let releaseMonitor {
            NSEvent.removeMonitor(releaseMonitor)
        }
        releaseMonitor = nil
        releaseTimeout?.cancel()
        releaseTimeout = nil
        suppressedKeyUps = []
    }
}
