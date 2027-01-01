import AppKit
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import KiwiDeskCore

/// A wallpaper read from its file (#4528): which files may be opened,
/// and how one is laid on its screen.
@Suite("Wallpaper pictures (#4528)", .serialized)
@MainActor
struct WallpaperPictureTests {
    private let canvas = CGSize(width: 40, height: 20)
    private let name = String(repeating: "a", count: 64) + ".png"

    private func makeFolder() -> URL {
        let folder =
            testTemporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(
            at: folder,
            withIntermediateDirectories: true
        )
        return folder
    }

    // MARK: the layout

    @Test("each scaling lays a square picture as macOS does")
    func rects() {
        let size = CGSize(width: 10, height: 10)
        func rect(_ scaling: WallpaperFit.Scaling) -> CGRect? {
            WallpaperFit(scaling: scaling).rect(of: size, on: canvas)
        }
        #expect(rect(.fill) == CGRect(x: 0, y: -10, width: 40, height: 40))
        #expect(rect(.fit) == CGRect(x: 10, y: 0, width: 20, height: 20))
        #expect(rect(.stretch) == CGRect(origin: .zero, size: canvas))
        #expect(rect(.center) == nil)
    }

    @Test("macOS's options name the scaling, a missing clip fits")
    func options() {
        func fit(
            _ scaling: NSImageScaling?,
            clips: Bool?
        ) -> WallpaperFit.Scaling {
            var options: [NSWorkspace.DesktopImageOptionKey: Any] = [:]
            options[.imageScaling] = scaling.map {
                NSNumber(value: $0.rawValue)
            }
            options[.allowClipping] = clips.map(NSNumber.init)
            return WallpaperFit(options).scaling
        }
        #expect(fit(.scaleProportionallyUpOrDown, clips: true) == .fill)
        #expect(fit(.scaleProportionallyUpOrDown, clips: false) == .fit)
        #expect(fit(nil, clips: nil) == .fit)
        #expect(fit(.scaleAxesIndependently, clips: true) == .stretch)
        #expect(fit(.scaleNone, clips: true) == .center)
        let faint = NSColor.red.withAlphaComponent(0.2)
        #expect(WallpaperFit([.fillColor: faint]).color?.alpha == 1)
    }

    /// One colour over another tells the picture from what is under it.
    @Test("the fill colour shows where the picture leaves room")
    func pixels() throws {
        let folder = makeFolder()
        let file = folder.appendingPathComponent("red.png")
        try Self.write(.init(red: 1, green: 0, blue: 0, alpha: 1), to: file)
        let blue = CGColor(red: 0, green: 0, blue: 1, alpha: 1)
        func corner(_ scaling: WallpaperFit.Scaling) throws -> [UInt8] {
            let picture = try #require(
                WindowPicture.wallpaper(
                    in: file,
                    fit: WallpaperFit(scaling: scaling, color: blue),
                    canvas: canvas
                )
            )
            return try Self.firstPixel(of: picture)
        }
        let fitted = try corner(.fit)
        #expect(fitted[0] > 200 && fitted[2] < 60, "\(fitted)")
        let filled = try corner(.fill)
        #expect(filled[0] < 60 && filled[2] > 200, "\(filled)")
        #expect(
            WindowPicture.wallpaper(
                in: folder.appendingPathComponent("none.png"),
                fit: WallpaperFit(scaling: .fill),
                canvas: canvas
            ) == nil
        )
    }

    /// Blue, green, red, alpha.
    private static func firstPixel(of picture: WindowPicture) throws
        -> [UInt8]
    {
        let surface = try #require(picture.contents) as! IOSurfaceRef
        IOSurfaceLock(surface, .readOnly, nil)
        defer { IOSurfaceUnlock(surface, .readOnly, nil) }
        let bytes = IOSurfaceGetBaseAddress(surface)
            .assumingMemoryBound(to: UInt8.self)
        return (0..<4).map { bytes[$0] }
    }

    private static func write(_ color: CGColor, to file: URL) throws {
        let context = try #require(
            CGContext(
                data: nil,
                width: 10,
                height: 10,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        context.setFillColor(color)
        context.fill(CGRect(x: 0, y: 0, width: 10, height: 10))
        let image = try #require(context.makeImage())
        let destination = try #require(
            CGImageDestinationCreateWithURL(
                file as CFURL,
                UTType.png.identifier as CFString,
                1,
                nil
            )
        )
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
    }

    // MARK: what may be opened

    @Test("only KiwiDesk's own copy is opened, and never a link")
    func readable() throws {
        let machine = makeFolder()
        let copies = WallpaperMachineCopies(machineDirectory: machine)
        try FileManager.default.createDirectory(
            at: copies.directory,
            withIntermediateDirectories: true
        )
        let own = copies.url(of: name)
        #expect(copies.readable(own) == nil)
        try Data([1]).write(to: own)
        #expect(copies.readable(own) == own)
        let home = FileManager.default.homeDirectoryForCurrentUser
        let sibling = machine.appendingPathComponent("wallpaper-2")
        for folder in [
            home.appendingPathComponent("Desktop"),
            home.appendingPathComponent("Library/Mobile Documents"),
            URL(fileURLWithPath: "/Volumes/Other"),
            URL(fileURLWithPath: "/System/Library/Desktop Pictures"),
            copies.directory.appendingPathComponent(".."),
            sibling,
        ] {
            let url = folder.appendingPathComponent(name)
            #expect(copies.readable(url) == nil, "\(url.path)")
        }
        let link = copies.url(of: String(repeating: "b", count: 64) + ".png")
        try FileManager.default.createSymbolicLink(
            at: link,
            withDestinationURL: own
        )
        #expect(copies.readable(link) == nil)
    }

    @Test("the core reads its own copy, and opens nothing else")
    func core() async throws {
        let core = makeTestCore()
        let display = DisplayID(1)
        let own = core.wallpaperCopies.url(of: name)
        try FileManager.default.createDirectory(
            at: core.wallpaperCopies.directory,
            withIntermediateDirectories: true
        )
        try Self.write(.init(red: 1, green: 0, blue: 0, alpha: 1), to: own)
        var shown = URL(fileURLWithPath: "/Users/Shared/other.png")
        let seams = core.lookWallpaperSeams
        seams.desk = WallpaperDesk(
            current: { _ in shown },
            set: { _, _ in false },
            fit: { _ in WallpaperFit(scaling: .fill) }
        )
        seams.canvas = { _ in
            ScreenCanvas(points: CGSize(width: 40, height: 20), scale: 1)
        }
        #expect(core.wallpaperPicture(on: display) == nil)
        shown = own
        let read = try #require(core.wallpaperPicture(on: display))
        #expect(await read.value != nil)
    }
}
