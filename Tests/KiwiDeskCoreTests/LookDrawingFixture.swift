import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A core wearing bundled Glass on screens of given sizes, whose
/// wallpaper sets and drawings are recorded (#3925).
@MainActor
final class LookDrawingFixture {
    struct Draw: Equatable {
        let look: String
        let size: CGSize
        let accent: String
    }

    let core = makeTestCore()
    var shown: [DisplayID: URL] = [:]
    var sets: [DisplayID] = []
    var draws: [Draw] = []
    /// Runs once while the next drawing is under way.
    var midDraw: (() -> Void)?
    /// A screen's hardware identity, its id's own where unstated.
    var uuids: [DisplayID: String] = [:]

    init(_ sizes: CGSize...) {
        for size in sizes { connect(size) }
        let seams = core.lookWallpaperSeams
        seams.desk = WallpaperDesk(
            current: { [unowned self] in shown[$0] },
            set: { [unowned self] url, display in
                let all = core.state.workspaces.allDisplays
                guard all.contains(where: { $0.id == display })
                else { return false }
                sets.append(display)
                shown[display] = url
                return true
            }
        )
        seams.canvas = { [unowned self] id in
            core.state.workspaces.allDisplays.first { $0.id == id }.map {
                ScreenCanvas(points: $0.frame.size, scale: 1)
            }
        }
        core.desktopMemory.readDisplayUUID = { [unowned self] in
            uuids[$0] ?? "uuid-\($0.raw)"
        }
        seams.draw = { [unowned self] look, settings, canvas in
            let accent = settings.borderStyle.focusedColor
            draws.append(
                Draw(look: look, size: canvas.points, accent: accent)
            )
            await Task.yield()
            midDraw?()
            midDraw = nil
            return Task.isCancelled ? nil : Self.image(canvas.pixels)
        }
        glass.pick(into: &core.tiler.settings)
        seams.armed = true
    }

    /// Glass 2 wearing Glass's drawing on one wide screen, reported.
    static func worn() async throws -> LookDrawingFixture {
        let desk = LookDrawingFixture(wide)
        await desk.report()
        _ = try await desk.core.lookWithOwnWallpaper(desk.glass)?.look
        #expect(desk.sets == [DisplayID(1)])
        desk.sets = []
        desk.draws = []
        return desk
    }

    var glass: ShelfLook { bundled("Glass") }

    func bundled(_ name: String) -> ShelfLook {
        core.bundledLooks.first { $0.name == name }!
    }

    var live: LookWallpaper? { core.tiler.settings.lookWallpaper }

    func saved(_ name: String) -> ShelfLook? {
        core.userLooks.first { $0.name == name }
    }

    /// Adds a screen right of the others; its report is `report()`.
    @discardableResult
    func connect(_ size: CGSize) -> DisplayID {
        let all = core.state.workspaces.allDisplays
        let id = DisplayID(UInt32(all.count + 1))
        core.state.workspaces.upsertDisplay(
            Display(
                id: id,
                name: "S\(all.count)",
                frame: CGRect(
                    origin: CGPoint(
                        x: all.map(\.frame.maxX).max() ?? 0,
                        y: 0
                    ),
                    size: size
                )
            )
        )
        return id
    }

    /// A settled screen report, its drawing awaited.
    func report() async {
        core.handleScreenChange(announcing: false)
        await drawn()
    }

    func drawn() async {
        await core.lookWallpaperSeams.drawing?.value
    }

    /// A flat picture, small enough for a suite; one size is one file.
    static func image(_ size: CGSize) -> CGImage? {
        let context = CGContext(
            data: nil,
            width: Int(size.width),
            height: Int(size.height),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )
        return context?.makeImage()
    }

    static let wide = CGSize(width: 160, height: 100)
    static let tall = CGSize(width: 90, height: 160)
}
