import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk

/// An icon that opens a menu rests in the same ink as an icon that is
/// a button (#4152): a borderless menu paints its label over any ink
/// the label names, so the trash of a shortcut shared by profiles
/// stood out from the trash beside it.
///
/// Main-actor spend: three small bitmaps in light and in dark.
///
/// The symbol is a solid one: at 1x a menu blends the thin strokes of
/// the trash with the ground, so its strongest pixel falls short of
/// the ink (0.585 for 0.625 on CI's display).
@Suite("Icon menus rest in the icon ink", .tags(.census))
@MainActor
struct IconMenuInkTests {
    /// The strongest ink a view draws on the plate: the largest
    /// distance of any pixel's luminance from the ground's.
    private func ink(_ view: some View, dark: Bool) throws -> CGFloat {
        let host = NSHostingView(
            rootView: view.font(.system(size: 40))
                .frame(width: 80, height: 80)
                .background(dark ? Color.black : Color.white)
        )
        let window = NSWindow(
            contentRect: NSRect(x: -9000, y: -9000, width: 80, height: 80),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let rep = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: 160,
                pixelsHigh: 160,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        )
        rep.size = NSSize(width: 80, height: 80)
        host.cacheDisplay(in: host.bounds, to: rep)
        let ground: CGFloat = dark ? 0 : 1
        var strongest: CGFloat = 0
        for x in 0..<160 {
            for y in 0..<160 {
                guard let pixel = rep.colorAt(x: x, y: y) else { continue }
                let level =
                    0.2126 * pixel.redComponent
                    + 0.7152 * pixel.greenComponent
                    + 0.0722 * pixel.blueComponent
                strongest = max(strongest, abs(level - ground))
            }
        }
        return strongest
    }

    private static let symbol = "square.fill"

    private var icon: some View {
        Label("Remove", systemImage: Self.symbol).labelStyle(.iconOnly)
    }

    @Test("a menu's icon matches a button's, in both modes")
    func inksMatch() throws {
        for dark in [false, true] {
            let button = try ink(
                Button {
                } label: {
                    Image(systemName: Self.symbol)
                }
                .buttonStyle(.borderless)
                .iconHoverChip(),
                dark: dark
            )
            let menu = try ink(
                Menu {
                    Button("One") {}
                } label: {
                    icon
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .neutralIconMenuLabel()
                .fixedSize()
                .iconHoverChip(),
                dark: dark
            )
            let text = try ink(
                Menu {
                    Button("One") {}
                } label: {
                    icon
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .neutralMenuLabel()
                .fixedSize()
                .iconHoverChip(),
                dark: dark
            )
            #expect(button > 0.3, "drew nothing")
            #expect(abs(menu - button) < 0.03, "\(menu) beside \(button)")
            // What the icons drew before, or the match above says
            // nothing.
            #expect(text - button > 0.05, "\(text) beside \(button)")
        }
    }

    /// An icon menu takes the icon buttons' hover chip, a worded one
    /// `menuTriggerHover()`, so the chip on a chain says which it is.
    @Test("no icon menu takes the worded menus' ink")
    nonisolated func iconMenusNameTheirInk() throws {
        var icons = 0
        for file in try ChromeScanRoots.sources(from: #filePath) {
            let source = try SourceScan.strippedSource(at: file)
                .filter { !$0.isWhitespace }
            icons += source.occurrences(of: ".neutralIconMenuLabel()")
            // A chain runs between two braces, in either order.
            for chain in source.split(whereSeparator: { "{}".contains($0) })
            where chain.contains(".neutralMenuLabel()") {
                #expect(
                    !chain.contains(".iconHoverChip(")
                        && !chain.contains(".iconButtonAffordance("),
                    "\(file.lastPathComponent)"
                )
            }
        }
        #expect(icons >= 3)
    }
}
