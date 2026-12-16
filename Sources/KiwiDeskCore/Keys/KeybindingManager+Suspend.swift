/// The Settings recorder's hold on every hotkey (#213).
extension KeybindingManager {
    /// True while a Settings shortcut recorder holds the hotkeys.
    public var isSuspended: Bool { suspended }

    /// True while that recorder also hears the chords macOS would
    /// answer first (#3136).
    public var recordsMacOSChords: Bool {
        suspended && macOSChords.recorder != nil
    }

    /// Suspends hotkey registration during recorder capture.
    public func suspend() {
        guard !suspended else { return }
        suspended = true
        deactivate()
    }

    /// Resumes hotkeys after recorder capture, and lets go of the
    /// chords it took from macOS (#3136).
    public func resume() {
        guard suspended else { return }
        suspended = false
        macOSChords.recorder = nil
        activate(currentLayer)
    }
}
