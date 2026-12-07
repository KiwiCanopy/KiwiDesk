import CoreGraphics
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// **A laid-out arrangement fits the canvas it was given.**
///
/// The defect: on a canvas that hosts no chips at all, the
/// minimum-card floor beat the fit outright, so the displays
/// were drawn at chip-holding size regardless of the canvas. It
/// shipped as a display rectangle drawn outside its own Home card
/// and across the subtitle beneath it.
///
/// Guarded by **arithmetic over the returned rects**, never by a
/// scan for the parameter: a scan would pass the moment someone
/// passed the flag and still mis-sized the canvas, and it is the
/// geometry that was wrong.
@Suite("Monitor arrangement fits its canvas")
struct ScreenArrangementFitTests {
    private func display(
        _ id: UInt32,
        _ frame: CGRect
    ) -> Display {
        Display(
            id: DisplayID(id),
            name: "D\(id)",
            frame: frame
        )
    }

    /// One 16:10 display, the single-display desk the Home card
    /// draws for most users.
    private var single: [Display] {
        [display(1, CGRect(x: 0, y: 0, width: 2560, height: 1600))]
    }

    /// A laptop under a desk display — a height-bound shape.
    private var stacked: [Display] {
        [
            display(1, CGRect(x: 0, y: 0, width: 2560, height: 1440)),
            display(2, CGRect(x: 300, y: 1440, width: 1440, height: 900)),
        ]
    }

    /// The Home card's own thumbnail size: the desktop plate's
    /// interior at the grid's minimum card width (#786 —
    /// `SettingsTheme.plateHeight` minus the Screens tile's
    /// 8 pt padding on each side and the plate's 4 pt
    /// `topAir`, inside a 240 pt card).
    private let cardCanvas = CGSize(
        width: 240 - 16,
        height: SettingsTheme.plateHeight - 16 - 4
    )

    @Test("a chip-less canvas holds every display")
    func chipLessFitsTheCanvas() {
        for displays in [single, stacked] {
            let layout = ScreenArrangement.layout(
                displays: displays,
                mainID: DisplayID(1),
                canvas: cardCanvas,
                hostsChips: false
            )
            #expect(!layout.displays.isEmpty)
            for drawn in layout.displays {
                #expect(
                    drawn.rect.maxX <= cardCanvas.width + 0.5,
                    "a display overflows the canvas horizontally"
                )
                #expect(
                    drawn.rect.maxY <= cardCanvas.height + 0.5,
                    "a display overflows the canvas vertically"
                )
                #expect(drawn.rect.minX >= -0.5)
                #expect(drawn.rect.minY >= -0.5)
            }
        }
    }

    /// The main card's floor makes room for its Follows main strip
    /// (#3805), which is what says `strip` is read at all: on a
    /// canvas where the floor binds, the main card grows.
    @Test("the strip raises the main card's floor")
    func stripRaisesTheFloor() throws {
        let bare = ScreenArrangement.layout(
            displays: stacked,
            mainID: DisplayID(1),
            canvas: cardCanvas
        )
        let strip = ScreenArrangement.layout(
            displays: stacked,
            mainID: DisplayID(1),
            canvas: cardCanvas,
            strip: true
        )
        let bareMain = try #require(
            bare.displays.first { $0.id == DisplayID(1) }
        )
        let stripMain = try #require(
            strip.displays.first { $0.id == DisplayID(1) }
        )
        #expect(stripMain.rect.height > bareMain.rect.height)
    }

    /// The strip wraps: more Spaces than one line holds take a
    /// second line, and a wider strip holds them on fewer.
    @Test("the strip wraps with what it holds")
    func stripWraps() {
        let narrow = FollowsMainStrip.lines(count: 8, width: 120)
        #expect(FollowsMainStrip.lines(count: 1, width: 120) == 1)
        #expect(narrow > 1)
        #expect(FollowsMainStrip.lines(count: 8, width: 1200) < narrow)
        #expect(
            FollowsMainStrip.room(lines: 2)
                > FollowsMainStrip.room(lines: 1)
        )
    }
}
