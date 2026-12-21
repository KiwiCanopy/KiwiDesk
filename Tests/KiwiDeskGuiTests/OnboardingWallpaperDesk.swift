import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// What was announced, named in the turn that spoke it: another
/// suite may switch the language across an await.
enum OnboardingWallpaperSaid: Equatable {
    case cue, drawingFailed, setFailed
    case other(String)

    @MainActor init(_ text: String) {
        switch text {
        case LookWallpaperDrawingCue.label: self = .cue
        case LookFailures.drawing: self = .drawingFailed
        case OnboardingWallpaperModel.setFailed: self = .setFailed
        default: self = .other(text)
        }
    }
}

/// A step wearing Glass whose drawings and sets the test answers.
@MainActor
final class OnboardingWallpaperDesk {
    let model = OnboardingModel()
    var live = TilingSettings()
    var draws: [String] = []
    var sets: [String] = []
    var announced: [OnboardingWallpaperSaid] = []
    var lastWords = ""
    var restores = 0
    var draftPending = false
    var baselineLive = true
    /// Whether the screens show the live wallpaper.
    var onScreen = true
    /// Whether the starting look had a picture Revert returns.
    var startsPictured = false
    /// Glass sized for no screens, never the machine's: the
    /// runner's screens derive another Glass (#4115).
    let looks = LookCatalog.bundled(sizes: [])
    private var drawing: CheckedContinuation<Bool, Never>?
    private var ready: (@MainActor (Bool) -> Void)?

    init() {
        let core = makeTestCore()
        look("Glass").apply(to: &live)
        model.shelfLooks = { [unowned self] in looks }
        model.tilingSettings = { [unowned self] in live }
        model.settingsDraftPending = { [unowned self] in draftPending }
        model.captureShelfBaseline = { core.tourBaseline() }
        model.baselineIsLive = { [unowned self] _ in baselineLive }
        model.onPaintShelf = { [unowned self] look, palette in
            live = KiwiCore.painted(live, look: look, palette: palette)
        }
        model.onRestoreShelf = { [unowned self] _ in
            restores += 1
            return true
        }
        model.wallpaper.patience = {}
        model.wallpaper.isShown = { [unowned self] in onScreen }
        model.wallpaper.announce = { [unowned self] in
            announced.append(OnboardingWallpaperSaid($0))
            lastWords = $0
        }
        model.wallpaper.draw = { [unowned self] look in
            draws.append(look.name)
            let drawn = await withCheckedContinuation { drawing = $0 }
            guard drawn else { return nil }
            var worn = look
            worn.wallpaper = .drawn(look: look.name, [1: "a.png"])
            return worn
        }
        model.onSetWallpaper = { [unowned self] look, ready in
            sets.append(look.name)
            live.lookWallpaper = look.wallpaper
            self.ready = ready
        }
        model.revertReturnsWallpaper = { [unowned self] _ in
            startsPictured
        }
        model.wallpaperReplaced = { [unowned self] _ in
            startsPictured && live.lookWallpaper != nil
        }
        model.beginPresentation(at: .looks)
    }

    func look(_ name: String) -> ShelfLook {
        looks.first { $0.name == name }!
    }

    func palette(_ name: String) -> ColorPalette {
        PaletteCatalog.bundled().first { $0.name == name }!
    }

    func press() async {
        model.setLookWallpaper()
        // A hang guard alone: a few turns reach the drawing.
        for _ in 0..<1_000 where drawing == nil { await Task.yield() }
        #expect(drawing != nil, "the press never drew")
    }

    /// Ends the drawing and lets the press take it.
    func drawn(_ made: Bool = true) async {
        drawing?.resume(returning: made)
        drawing = nil
        for _ in 0..<20 { await Task.yield() }
    }

    func shown(_ landed: Bool) {
        ready?(landed)
        ready = nil
    }
}
