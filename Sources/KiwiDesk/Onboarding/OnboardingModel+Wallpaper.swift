import KiwiDeskCore

/// The looks step's wallpaper button (#4115): which look it draws,
/// and the write a finished drawing makes. It sets the picture alone,
/// so a chosen palette stays.
extension OnboardingModel {
    /// What the line beside the button says.
    enum WallpaperLine: Equatable {
        /// No shipped look is worn, so the button is greyed.
        case pickFirst
        /// A press replaces the wallpaper, and Revert returns it where
        /// the look the tour started with had one.
        case replaces(revertReturnsIt: Bool)
        /// A press in this tour set it.
        case isOn
        case failed(String)
    }

    /// The shipped look the live settings wear, its own colours or
    /// not: one worn whole before one recoloured, then the one whose
    /// drawing is on.
    var wornShelfLook: ShelfLook? {
        _ = looksRevision
        let live = tilingSettings()
        let worn = shelfLooks().filter { $0.match(live) != .none }
        return worn.first { $0.match(live) == .applied }
            ?? worn.first { $0.carriesOwnDrawing(in: live) }
            ?? worn.first
    }

    var wallpaperLine: WallpaperLine {
        guard let look = wornShelfLook else { return .pickFirst }
        let stored = look.carriesOwnDrawing(in: tilingSettings())
        switch wallpaper.phase {
        case .failed(let reason): return .failed(reason)
        case .rest where stored && wallpaper.landed == look.name:
            return .isOn
        case .rest, .drawing:
            // A press on the stored drawing changes nothing Revert
            // could return, so it promises nothing.
            return .replaces(
                revertReturnsIt: !stored
                    && revertReturnsWallpaper(liveBaseline)
            )
        }
    }

    /// The button: draws the worn look's wallpaper and sets it, unless
    /// the profile, the look or a Settings draft moved meanwhile.
    func setLookWallpaper() {
        guard !settingsDraftPending(), let look = wornShelfLook,
            let before = captureShelfBaseline()
        else { return }
        wallpaper.set(look) { [weak self] drawn, ready in
            guard let self, baselineIsLive(before),
                !settingsDraftPending(), wornShelfLook?.name == look.name
            else { return false }
            holdBaseline(before)
            onSetWallpaper(drawn, ready)
            refreshLooks()
            return true
        }
    }
}
