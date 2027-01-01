import AppKit
import CoreImage
import KiwiDeskCore
import SwiftUI

/// What one opening of the Space overview draws with (#4528): the
/// windows' pictures and icons and each screen's wallpaper. Let go at
/// the close, so no picture outlives it.
@MainActor
final class SpaceOverviewArt {
    /// How the windows are drawn, fixed for the opening: a permission
    /// given or taken meanwhile counts from the next.
    enum Mode { case pictures, panels }

    struct Wallpaper {
        let sharp: WindowPicture
        let blurred: CGImage?
    }

    private(set) var pictures: [WindowID: WindowPicture] = [:]
    private(set) var wallpapers: [DisplayID: Wallpaper] = [:]
    /// Whether a window without a picture shows a plate now; the first
    /// moments show nothing, since most pictures arrive within them.
    var showsPlaceholders: Bool
    let mode: Mode
    private var icons: [pid_t: NSImage] = [:]
    private let readIcon: (pid_t) -> NSImage?
    private static let context = CIContext()

    init(
        mode: Mode = .pictures,
        readIcon: @escaping (pid_t) -> NSImage? = {
            NSRunningApplication(processIdentifier: $0)?.icon
        }
    ) {
        self.mode = mode
        // A panel waits for no picture.
        showsPlaceholders = mode == .panels
        self.readIcon = readIcon
    }

    func icon(_ pid: pid_t) -> NSImage? {
        if let icon = icons[pid] { return icon }
        let icon = readIcon(pid)
        icons[pid] = icon
        return icon
    }

    func take(_ picture: WindowPicture, of id: WindowID) {
        pictures[id] = picture
    }

    func take(wallpaper: WindowPicture, on display: DisplayID, width: CGFloat)
    {
        wallpapers[display] = Wallpaper(
            sharp: wallpaper,
            blurred: Self.blurred(wallpaper, width: width)
        )
    }

    func dropWallpaper(on display: DisplayID) { wallpapers[display] = nil }

    /// 40 pt of blur over a screen `width` points wide, worked out at a
    /// quarter of its size.
    private static func blurred(
        _ picture: WindowPicture,
        width: CGFloat
    ) -> CGImage? {
        guard let contents = picture.contents,
            CFGetTypeID(contents as CFTypeRef) == IOSurfaceGetTypeID()
        else { return nil }
        let surface = unsafeDowncast(
            contents as AnyObject,
            to: IOSurfaceRef.self
        )
        let full = CIImage(ioSurface: surface)
        let scale = width / 4 / max(full.extent.width, 1)
        let small = full.transformed(
            by: CGAffineTransform(scaleX: scale, y: scale)
        )
        return context.createCGImage(
            small.clampedToExtent().applyingGaussianBlur(sigma: 10),
            from: small.extent.integral
        )
    }
}

/// The colours of one appearance, as layers take them.
@MainActor
struct SpaceOverviewPaint {
    let ground: CGColor
    let edge: CGColor
    let hover: CGColor
    let ringGap: CGColor
    let ring: CGColor
    /// Of the marks that are never the focus colour.
    let strong: CGColor
    let panel: CGColor
    let panelEdge: CGColor
    /// On a panel.
    let ink: CGColor
    let isPlain: Bool
    /// Increase Contrast.
    let isStrong: Bool

    init(_ appearance: NSAppearance, ring hex: String) {
        isPlain = LiquidGlassGate.reducesTransparency
        let isStrong = LiquidGlassGate.increasesContrast
        self.isStrong = isStrong
        var colors: [CGColor] = []
        appearance.performAsCurrentDrawingAppearance {
            colors = [
                SettingsTheme.overviewGround,
                isStrong
                    ? SettingsTheme.overviewStrongEdge
                    : SettingsTheme.overviewEdge,
                SettingsTheme.overviewHover,
                SettingsTheme.overviewRingGap,
                Color(kiwiHex: hex),
                SettingsTheme.overviewPanel,
                isStrong
                    ? SettingsTheme.overviewStrongEdge
                    : SettingsTheme.overviewPanelEdge,
                SettingsTheme.ink,
                SettingsTheme.overviewStrongEdge,
            ].map { NSColor($0).cgColor }
        }
        ground = colors[0]
        edge = colors[1]
        hover = colors[2]
        ringGap = colors[3]
        ring = colors[4]
        panel = colors[5]
        panelEdge = colors[6]
        ink = colors[7]
        strong = colors[8]
    }
}
