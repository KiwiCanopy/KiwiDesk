import KiwiDeskCore
import SwiftUI

/// The looks step's Set Look's Wallpaper (#4115): one press's way from
/// the drawing to the screen. Whether it may land and what it writes
/// are `OnboardingModel`'s, which owns the step's baseline.
@MainActor
@Observable
final class OnboardingWallpaperModel {
    enum Phase: Equatable {
        case rest
        /// Look `name`'s wallpaper is drawn, then set; a second press
        /// does nothing.
        case drawing(String)
        /// Why the last press set nothing, until the next press or
        /// pick.
        case failed(String)
    }

    private(set) var phase = Phase.rest
    /// The look whose wallpaper a press set since the tour opened. Only
    /// that reads "on": a stored one may have been changed by hand
    /// since, which a press would replace unwarned.
    private(set) var landed: String?
    /// Whether the screens still showed that picture when last read.
    private(set) var stillShown = false
    /// The press has run past the look picker's patience: the button
    /// dims and says so. A quick one shows nothing.
    private(set) var drawingShown = false
    @ObservationIgnored private var run: Task<Void, Never>?
    @ObservationIgnored private var cue: Task<Void, Never>?
    /// Which press is under way: one dropped while macOS takes the
    /// picture answers to nobody.
    @ObservationIgnored private var press = 0

    /// The look with its own wallpaper drawn, nil where none could be
    /// (`KiwiCore.lookWithOwnWallpaper`).
    var draw: (ShelfLook) async -> ShelfLook? = { _ in nil }
    /// Waits out the patience; a test holds it instead.
    var patience: () async -> Void = {
        try? await Task.sleep(for: LookPickerModel.drawingPatience)
    }
    /// Whether the screens show the live wallpaper
    /// (`KiwiCore.showsLiveWallpaper`).
    var isShown: () -> Bool = { false }
    var announce: (String) -> Void = {
        _ = DelayedAnnouncement.schedule($0)
    }

    var isDrawing: Bool {
        if case .drawing = phase { return true }
        return false
    }

    /// Draws `look`'s wallpaper and hands it to `land`, which writes
    /// it and reports whether the screens took it, or answers false
    /// where the press no longer applies.
    func set(
        _ look: ShelfLook,
        land:
            @escaping (ShelfLook, @escaping @MainActor (Bool) -> Void)
            -> Bool
    ) {
        guard !isDrawing else { return }
        drop()
        phase = .drawing(look.name)
        let current = press
        cue = Task { @MainActor [weak self] in
            await self?.patience()
            guard !Task.isCancelled, let self, press == current else {
                return
            }
            drawingShown = true
            announce(LookWallpaperDrawingCue.label)
        }
        run = Task { @MainActor [weak self] in
            guard let self else { return }
            let drawn = await draw(look)
            guard press == current else { return }
            guard let drawn else { return fail(LookFailures.drawing) }
            let applies = land(drawn) { [weak self] shown in
                guard let self, press == current else { return }
                guard shown else { return fail(Self.setFailed) }
                drop()
                landed = look.name
                reread()
            }
            if !applies { drop() }
        }
    }

    /// Reads the screens again: the picture may have been changed in
    /// System Settings while the tour was open (#4125).
    func reread() {
        if landed != nil { stillShown = isShown() }
    }

    /// A tour opens with every press behind it forgotten.
    func reset() {
        drop()
        landed = nil
    }

    /// Back to rest: a drawing under way sets nothing, and a picture
    /// macOS is taking lands unreported.
    func drop() {
        press += 1
        run?.cancel()
        cue?.cancel()
        run = nil
        cue = nil
        drawingShown = false
        phase = .rest
    }

    /// `drop` for a pick of look `name`, whose own drawing goes on.
    func drop(unlessDrawing name: String) {
        if phase != .drawing(name) { drop() }
    }

    private func fail(_ reason: String) {
        drop()
        phase = .failed(reason)
        announce(reason)
    }

    static var setFailed: String {
        L(
            "onboarding.looks.wallpaper.set_failed",
            "KiwiDesk couldn't set this look's wallpaper."
        )
    }
}
