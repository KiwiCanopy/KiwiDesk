import CoreGraphics
import Foundation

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
            return Self.page(canvas.points)
        }
        glass.pick(into: &core.tiler.settings)
        seams.armed = true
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

    /// A flat page, small enough for a suite; one size is one file.
    static func page(_ size: CGSize) -> Data? {
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: size)
        guard let consumer = CGDataConsumer(data: data),
            let context = CGContext(consumer: consumer, mediaBox: &box, nil)
        else { return nil }
        context.beginPDFPage(nil)
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

    static let wide = CGSize(width: 160, height: 100)
    static let tall = CGSize(width: 90, height: 160)
}
