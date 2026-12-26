import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk

/// The fade's mask at rest leaves the content whole: `.primary` in
/// a gradient is the 85 % label ink, which drew the last row dimmed
/// with nothing below it (#4305).
/// `@MainActor` for `ImageRenderer`: two 20 by 100 pt renders.
@MainActor
@Suite("More-below fade ink (#4305)")
struct MoreBelowFadeInkTests {
    @Test("nothing below dims nothing", arguments: [ColorScheme.light, .dark])
    func wholeAtRest(scheme: ColorScheme) throws {
        let renderer = ImageRenderer(
            content: MoreBelowFade().fade
                .frame(width: 20, height: 100)
                .environment(\.colorScheme, scheme)
        )
        renderer.scale = 1
        let rep = NSBitmapImageRep(
            cgImage: try #require(renderer.cgImage)
        )
        try #require(rep.pixelsHigh == 100)
        let faint = try (0..<rep.pixelsHigh).filter { row in
            try #require(rep.colorAt(x: 10, y: row)).alphaComponent < 0.99
        }
        #expect(faint.isEmpty, "dimmed rows \(faint)")
    }
}
