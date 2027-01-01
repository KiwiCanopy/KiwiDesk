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
    private func view(
        _ picture: WindowPicture
    ) throws -> (view: SpaceOverviewView, art: CALayer) {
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
        let layer = try #require(view.windowLayers[WindowID(1)])
        return (view, try #require(layer.box.sublayers?.first))
    }

    private func shown(
        _ picture: WindowPicture,
        then next: WindowPicture? = nil
    ) throws -> (art: CALayer, part: CGRect) {
        let (view, art) = try view(picture)
        if let next { view.show(next, of: WindowID(1)) }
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

    /// A hidden Space's window keeps its size until it is shown, and
    /// macOS fills another shape with empty bands.
    @Test("a stream asks for the real window's shape, as large as needed")
    func realShape() throws {
        let rig = SpaceOverviewRig([
            [
                .init(
                    id: "1",
                    windows: [1],
                    isShown: true,
                    sizes: [1: CGSize(width: 2000, height: 1000)]
                )
            ]
        ])
        rig.open()
        let column = rig.model.columns[0]
        let size = try #require(
            SpaceOverviewStreams.wants(
                spaces: column.spaces,
                geometry: column.geometry,
                offset: column.offset.target,
                pixelsPerPoint: 2
            ).first?.size
        )
        let place = try #require(column.spaces[0].windows[0].frame).size
        let scale = column.geometry.scale * 2
        #expect(abs(size.width - 2 * size.height) <= 2)
        #expect(abs(size.height - place.height * scale) <= 1)
    }

    @Test(
        "its size fills the place and never passes the window's own",
        arguments: [
            (
                CGSize(width: 1000, height: 800),
                CGSize(width: 800, height: 640)
            ),
            (
                CGSize(width: 400, height: 1600),
                CGSize(width: 400, height: 1600)
            ),
            (
                CGSize(width: 3200, height: 640),
                CGSize(width: 3200, height: 640)
            ),
            (.zero, CGSize(width: 800, height: 640)),
        ]
    )
    func asked(_ real: CGSize, _ expected: CGSize) {
        let size = SpaceOverviewStreams.pictureSize(
            of: real,
            filling: CGSize(width: 800, height: 640),
            scale: 1
        )
        #expect(size == expected)
    }

    // MARK: in pixels

    /// Twice as high as its place is: red in the top tenth, green in
    /// the lower half, blue between.
    private func marked() throws -> WindowPicture {
        var made: CVPixelBuffer?
        CVPixelBufferCreate(
            nil,
            500,
            800,
            kCVPixelFormatType_32BGRA,
            [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary]
                as CFDictionary,
            &made
        )
        let buffer = try #require(made)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let bytes = try #require(CVPixelBufferGetBaseAddress(buffer))
            .assumingMemoryBound(to: UInt8.self)
        let row = CVPixelBufferGetBytesPerRow(buffer)
        for y in 0..<800 {
            for x in 0..<500 {
                let at = bytes + y * row + x * 4
                at[0] = y >= 80 && y < 400 ? 255 : 0
                at[1] = y >= 400 ? 255 : 0
                at[2] = y < 80 ? 255 : 0
                at[3] = 255
            }
        }
        return WindowPicture(buffer)
    }

    /// Where a unit rect begins turns with the tree's geometry, so the
    /// whole view is drawn, not the numbers read.
    @Test("a tall picture in a lower place shows its top")
    func topRow() throws {
        let (view, art) = try view(marked())
        // Gives the view the flipped tree it has on a screen.
        let window = NSWindow(
            contentRect: view.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.draw()
        let root = try #require(view.layer)
        // A surface is drawn only once its layer is committed.
        CATransaction.flush()
        // Says which end of the bitmap is the view's top. After the
        // commit, whose layout pass may cover it.
        let top = CALayer()
        top.backgroundColor = CGColor(srgbRed: 1, green: 0, blue: 1, alpha: 1)
        top.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: 4)
        top.zPosition = 1_000
        root.addSublayer(top)
        let (width, height) = (Int(view.bounds.width), Int(view.bounds.height))
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        // The view counts from the top, a bitmap context from the bottom.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        root.render(in: context)
        let bytes = try #require(context.data)
            .assumingMemoryBound(to: UInt8.self)
        func colour(_ x: CGFloat, _ y: CGFloat) -> [Bool] {
            let at = bytes + Int(y) * width * 4 + Int(x) * 4
            return (0..<3).map { at[$0] > 128 }
        }
        #expect(colour(CGFloat(width) / 2, 1) == [true, false, true])
        let place = root.convert(art.bounds, from: art)
        func at(_ share: CGFloat) -> [Bool] {
            colour(place.midX, place.minY + place.height * share)
        }
        #expect(at(0.1) == [true, false, false])
        #expect(at(0.3) == [false, false, true])
        #expect(at(0.9) == [false, false, true])
    }
}
