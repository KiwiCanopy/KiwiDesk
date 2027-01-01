import AppKit
import CoreVideo
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A live preview never stretches (#4576).
@Suite("The Space overview's pictures keep their shape (#4576)")
@MainActor
struct SpaceOverviewPictureShapeTests {
    private func picture(_ width: Int, _ height: Int) throws
        -> WindowPicture
    {
        var made: CVPixelBuffer?
        CVPixelBufferCreate(
            nil,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary]
                as CFDictionary,
            &made
        )
        return WindowPicture(try #require(made))
    }

    /// The window of 1000 by 800 alone in its Space.
    private func shown(
        _ picture: WindowPicture,
        then next: WindowPicture? = nil
    ) throws -> (art: CALayer, part: CGRect) {
        let rig = SpaceOverviewRig(
            [[.init(id: "1", windows: [1], isShown: true)]]
        )
        rig.open()
        rig.rest()
        let pictures = SpaceOverviewArt(readIcon: { _ in nil })
        pictures.take(picture, of: WindowID(1))
        let view = SpaceOverviewView(
            model: rig.model,
            column: rig.model.columns[0],
            art: pictures,
            look: SpaceBarLook(),
            ringHex: "#FFFFFF",
            showsLine: true
        )
        view.draw()
        if let next { view.show(next, of: WindowID(1)) }
        let layer = try #require(view.windowLayers[WindowID(1)])
        let art = try #require(layer.box.sublayers?.first)
        #expect(art.contents != nil)
        return (art, art.contentsRect)
    }

    /// How much wider than high a point of `picture` is drawn.
    private func stretch(
        _ shown: (art: CALayer, part: CGRect),
        _ picture: WindowPicture
    ) -> CGFloat {
        let across =
            shown.art.bounds.width
            / (shown.part.width * picture.size.width)
        let down =
            shown.art.bounds.height
            / (shown.part.height * picture.size.height)
        return across / down
    }

    @Test(
        "one of another shape is cut, from its top left",
        arguments: [(2000, 800), (500, 800), (300, 900)]
    )
    func cut(_ width: Int, _ height: Int) throws {
        let picture = try picture(width, height)
        let shown = try shown(picture)
        #expect(abs(stretch(shown, picture) - 1) < 0.001)
        #expect(shown.part.origin == .zero)
        #expect(max(shown.part.width, shown.part.height) == 1)
        #expect(min(shown.part.width, shown.part.height) < 0.99)
    }

    @Test("one of the window's shape is shown whole")
    func whole() throws {
        let part = try shown(try picture(500, 400)).part
        #expect(abs(part.width - 1) < 0.001)
        #expect(abs(part.height - 1) < 0.001)
    }

    @Test("the next picture is cut by its own shape")
    func next() throws {
        let second = try picture(2000, 800)
        let shown = try shown(try picture(500, 400), then: second)
        #expect(abs(stretch(shown, second) - 1) < 0.001)
    }
}
