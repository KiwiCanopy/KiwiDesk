import AppKit
import KiwiDeskCore

/// The tour's looks step wiring (#1720): each pick goes through
/// Core's one paint door; the Settings re-read rides the door's
/// own `onLiveProfileWritten`, wired beside `onCapturedLive`.
extension AppDelegate {
    func wireOnboardingLooks() {
        onboardingModel.shelfLooks = { [weak self] in
            self?.core.bundledLooks ?? []
        }
        onboardingModel.shelfPalettes = { [weak self] in
            self?.core.allPalettes ?? []
        }
        onboardingModel.spaceLabels = { [weak self] in
            guard let self else { return [] }
            return BarsPanelPreview.spaceLabels(
                of: core.loadGuiConfig()
            )
        }
        onboardingModel.settingsDraftPending = { [weak self] in
            self?.dashboardIfCreated?.hasUnsavedDraft ?? false
        }
        onboardingModel.captureShelfBaseline = { [weak self] in
            self?.core.tourBaseline()
        }
        onboardingModel.onPaintShelf = { [weak self] look, palette in
            guard let self else { return }
            onboardingModel.start.writingProfile {
                core.withUserMotion {
                    core.paintShelf(look: look, palette: palette)
                }
            }
        }
        onboardingModel.baselineIsLive = { [weak self] baseline in
            self?.core.describesLiveProfile(baseline) ?? false
        }
        onboardingModel.onRestoreShelf = { [weak self] baseline in
            guard let self else { return false }
            return onboardingModel.start.writingProfile {
                core.withUserMotion { core.restoreShelf(baseline) }
            }
        }
        wireOnboardingWallpaper()
    }

    /// The looks step's wallpaper button (#4115).
    private func wireOnboardingWallpaper() {
        onboardingModel.wallpaper.draw = { [weak self] look in
            await self?.core.lookWithOwnWallpaper(look)
        }
        onboardingModel.wallpaper.isShown = { [weak self] in
            self?.core.showsLiveWallpaper() ?? false
        }
        onboardingModel.onSetWallpaper = { [weak self] look, ready in
            guard let self else { return }
            onboardingModel.start.writingProfile {
                core.setTourWallpaper(look, ready: ready)
            }
        }
        onboardingModel.revertReturnsWallpaper = { [weak self] baseline in
            self?.core.revertReturnsWallpaper(baseline) ?? false
        }
        onboardingModel.wallpaperReplaced = { [weak self] baseline in
            self?.core.hasReplacedWallpaper(of: baseline) ?? false
        }
    }
}
