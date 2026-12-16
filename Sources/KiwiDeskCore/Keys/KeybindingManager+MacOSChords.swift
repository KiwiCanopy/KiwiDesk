import AppKit

extension KeyboardTap {
    /// The id the tap fires for the app strip's back key (#3136),
    /// beside `kiwiHubFollowID` and safe for the same reason.
    static let kiwiHubBackID: UInt32 = .max - 2
}

/// The chords taken from macOS (`MacOSChords`, #3136): KiwiHub's
/// back key, the shortcut recorder, and handing them back.
extension KeybindingManager {
    /// The chords a plain row takes through the tap now: ⌘Space only
    /// while Spotlight answers it, since a Carbon row there works
    /// without it, in a password field too.
    func takenMacOSChords() -> Set<KeyCombo> {
        let answers = spotlightAnswers()
        macOSChords.spotlightAnswers = answers
        return answers
            ? MacOSChords.all
            : MacOSChords.all.subtracting([MacOSChords.spotlight])
    }

    private func spotlightAnswers() -> Bool {
        SystemShortcut.spotlight.answeredChord(reading: readSymbolicHotkey)
            == MacOSChords.spotlight
    }

    /// Spotlight's shortcut may have been switched on, off or moved:
    /// the current layer's ⌘Space row changes door with it.
    func recheckSpotlight() {
        if spotlightMoved { activate(currentLayer) }
    }

    /// Whether Spotlight answers ⌘Space otherwise than at the last
    /// arming, so its row owes a Carbon registration or drops one.
    var spotlightMoved: Bool {
        macOSChords.spotlightAnswers.map { $0 != spotlightAnswers() }
            ?? false
    }

    /// Checks again each time System Settings, where the shortcut
    /// is changed, leaves the front.
    func watchSystemSettings() {
        guard macOSChords.settingsWatch == nil else { return }
        macOSChords.settingsWatch = NSWorkspace.shared.notificationCenter
            .addObserver(
                forName: NSWorkspace.didDeactivateApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] note in
                let app =
                    note.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication
                let id = app?.bundleIdentifier
                MainActor.assumeIsolated {
                    if id == MacOSChords.systemSettings {
                        self?.recheckSpotlight()
                    }
                }
            }
    }

    /// KiwiHub became key, switched sides or went: the tap takes or
    /// drops its back key where macOS would answer it.
    func takeBackChord(_ chord: KeyCombo?) {
        let back = chord.flatMap {
            MacOSChords.all.contains($0.unsided) ? $0 : nil
        }
        guard macOSChords.back != back else { return }
        macOSChords.back = back
        rearmKeyboardTap()
    }

    /// The back key's row; none while suspended or handed back, or
    /// where the layer binds the chord itself.
    func backRows() -> [SideTapRow] {
        guard let back = macOSChords.back, !macOSChords.yielded,
            !isSuspended, !layerBinds(back)
        else { return [] }
        return [
            SideTapRow(
                keyCode: back.keyCode,
                modifiers: back.modifiers,
                id: KeyboardTap.kiwiHubBackID
            )
        ]
    }

    /// Hands every `MacOSChords` press to an armed shortcut recorder,
    /// which macOS would otherwise keep it from; nil lets go. Only a
    /// suspended manager takes them, so `resume` ends it too.
    func recordMacOSChords(_ recorder: (@MainActor (KeyCombo) -> Void)?) {
        guard recorder != nil || macOSChords.recorder != nil else { return }
        macOSChords.recorder = recorder
        if isSuspended { _ = armKeyboardTap(.empty) }
    }

    /// The recorder's rows, every sided form of its own.
    func recordRows() -> [SideTapRow] {
        macOSChords.recording = [:]
        guard isSuspended, !macOSChords.yielded,
            macOSChords.recorder != nil
        else { return [] }
        return MacOSChords.sidedForms.map { form in
            let id = freshTapID()
            macOSChords.recording[id] = form
            return SideTapRow(
                keyCode: form.keyCode,
                modifiers: form.modifiers,
                id: id
            )
        }
    }

    /// Management stopped: macOS answers its own chords again
    /// until `retryKeyboardTap`.
    func yieldMacOSChords() {
        guard !macOSChords.yielded else { return }
        macOSChords.yielded = true
        activate(currentLayer)
    }

    /// Whether the current layer answers `chord` on both sides, as a
    /// row or a leader: a sided one does so only while sides are
    /// off; on, it wins its side alone.
    func layerBinds(_ chord: KeyCombo) -> Bool {
        let combos =
            Array(bindings(for: currentLayer).keys)
            + sequences(for: currentLayer).map(\.leader)
        return combos.contains {
            $0.unsided == chord.unsided
                && (!modifierSides || !$0.modifiers.isSided)
        }
    }
}
