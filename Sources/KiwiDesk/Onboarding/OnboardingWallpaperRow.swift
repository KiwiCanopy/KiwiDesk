import KiwiDeskCore
import SwiftUI

/// Set Look's Wallpaper between the looks and the palettes (#4115),
/// with what a press does, or how the last one went, beside it. The
/// row keeps the room of its longest line and of both button labels,
/// so nothing under it moves. Beside an unsaved Settings draft the
/// line and its room go: no press is possible then, and the page has
/// no height for both captions (`OnboardingLooksFitTests`).
struct OnboardingWallpaperRow: View {
    let model: OnboardingModel
    /// The page's caption on the draft that greys this step.
    let blockedBy: String?

    private var line: OnboardingModel.WallpaperLine { model.wallpaperLine }

    /// The line beside the button, nil where a draft greys the step.
    static func shown(
        _ line: OnboardingModel.WallpaperLine,
        blockedBy: String?
    ) -> String? {
        blockedBy == nil ? text(line) : nil
    }

    /// Never true where `shown` is nil: the warning is always read
    /// before a press (owner, 2026-12-20).
    static func pressable(
        _ line: OnboardingModel.WallpaperLine,
        blockedBy: String?
    ) -> Bool {
        shown(line, blockedBy: blockedBy) != nil && line != .pickFirst
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            button
            if let shown = Self.shown(line, blockedBy: blockedBy) {
                ZStack(alignment: .leading) {
                    ForEach(Self.lines, id: \.self) { text in
                        caption(text).hidden()
                    }
                    caption(shown)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var button: some View {
        Button {
            model.setLookWallpaper()
        } label: {
            ZStack {
                Text(Self.label).opacity(drawing ? 0 : 1)
                Text(LookWallpaperDrawingCue.label)
                    .opacity(drawing ? 1 : 0)
            }
        }
        .settingsActionButton()
        .fixedSize()
        .opacity(drawing ? Self.dimmed : 1)
        .disabled(!Self.pressable(line, blockedBy: blockedBy))
        .accessibilityLabel(
            drawing ? LookWallpaperDrawingCue.label : Self.label
        )
        .accessibilityHint(blockedBy ?? Self.text(line))
    }

    private var drawing: Bool { model.wallpaper.drawingShown }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(SettingsTheme.ink2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private static let dimmed = 0.5

    private static var label: String {
        L("onboarding.looks.wallpaper.set", "Set Look's Wallpaper")
    }

    /// Every line the row can show.
    private static var lines: [String] {
        [
            .pickFirst, .replaces(revertReturnsIt: false),
            .replaces(revertReturnsIt: true), .isOn,
            .failed(LookFailures.drawing),
            .failed(OnboardingWallpaperModel.setFailed),
        ].map(text)
    }

    static func text(_ line: OnboardingModel.WallpaperLine) -> String {
        switch line {
        case .pickFirst:
            L(
                "onboarding.looks.wallpaper.pick_first",
                "Pick a look to use its wallpaper."
            )
        case .replaces(revertReturnsIt: false):
            L(
                "onboarding.looks.wallpaper.warning",
                "This replaces your wallpaper. KiwiDesk doesn't keep "
                    + "the old one, so %1$@ won't bring it back. To go "
                    + "back, set it again yourself in %2$@.",
                L("onboarding.looks.revert", "Revert"),
                L(
                    "onboarding.looks.wallpaper.settings_path",
                    "System Settings ▸ Wallpaper"
                )
            )
        case .replaces(revertReturnsIt: true):
            L(
                "onboarding.looks.wallpaper.warning_own",
                "This replaces your wallpaper. %1$@ brings back your "
                    + "look's own.",
                L("onboarding.looks.revert", "Revert")
            )
        case .isOn: LookPickerText.ownWallpaper(.on, failure: nil)
        case .failed(let reason): reason
        }
    }
}
