import Foundation
import Testing

@testable import KiwiDeskCore

/// The looks `migratingLookColors` moves, as 6.3.0 shipped them and
/// as they come out, for its two suites (#4090). Frozen, so a later
/// retune leaves both alone.
enum LookColorsFixture {
    static let fill = "kiwishelf.fill_color"
    static let fade = "kiwishelf.fill_fade"
    static let ink = "space_bar.focused_item_color"

    /// A look as 6.3.0 shipped it, and the same look crossed.
    struct Shipped: CustomTestStringConvertible, Sendable {
        let was: ShelfLook
        let now: ShelfLook
        var testDescription: String { was.name }

        init(
            _ was: ShelfLook,
            colors: [String: String],
            style: [String: JSONValue] = [:]
        ) {
            self.was = was
            now = ShelfLook(
                name: was.name,
                style: was.style.merging(style) { $1 },
                colors: was.colors.merging(colors) { $1 }
            )
        }
    }

    /// 6.3.0's Kiwi 11: 6.2.1's Taskbar with the solid bar.
    private static let kiwi11: ShelfLook = {
        var look = Taskbar621.look
        look.name = "Kiwi 11"
        look.colors[fill] = "#2C2C2E"
        return look
    }()

    static let shipped = [
        Shipped(kiwi11, colors: [fill: "#000412"]),
        Shipped(
            KiwiOS09630.look,
            colors: [fill: "#F2F2F7", ink: "#C93400"]
        ),
        Shipped(
            Sakura630.look,
            colors: [fill: "#2A1A2CB3"],
            style: [fade: .number(0)]
        ),
    ]

    static func wearing(_ look: ShelfLook) -> TilingSettings {
        var settings = TilingSettings()
        look.apply(to: &settings)
        return settings
    }

    /// `look` worn, as #4080's step leaves it: KiwiOS 09 has lost its
    /// outline.
    static func settled(_ look: ShelfLook) -> TilingSettings {
        var settings = wearing(look)
        if look.name == "KiwiOS 09" { settings.kiwishelf.border = false }
        return settings
    }
}
