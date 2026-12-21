import AppKit
import Testing

@testable import KiwiDeskCore

/// The one colour → hex spelling (#4018): the inverse of
/// `HexColor.parse`, which the colour field, the border bump's dim
/// and the glow colour all write through.
@Suite("Hex colour strings")
struct HexColorStringTests {
    @Test("an opaque colour drops its alpha unless asked for it")
    func opaqueDropsAlpha() {
        let c = HexColor.RGBA(red: 1, green: 0.5, blue: 0, alpha: 1)
        #expect(c.hexString() == "#FF8000")
        #expect(c.hexString(alwaysAlpha: true) == "#FF8000FF")
    }

    @Test("a translucent colour keeps its alpha")
    func translucentKeepsAlpha() {
        let c = HexColor.RGBA(red: 0, green: 0, blue: 1, alpha: 0.5)
        #expect(c.hexString() == "#0000FF80")
    }

    @Test("components outside 0…1 clamp to one byte")
    func clamps() {
        let c = HexColor.RGBA(red: 1.2, green: -0.1, blue: 0, alpha: 1)
        #expect(c.hexString() == "#FF0000")
    }

    @Test("parse and the string round-trip")
    func roundTrips() throws {
        for hex in ["#0A84FF", "#12345678", "#FFFFFF"] {
            let c = try #require(HexColor.parse(hex))
            #expect(c.hexString() == hex)
        }
    }

    @Test("an NSColor reads its sRGB components")
    func readsAnNSColor() throws {
        let c = try #require(NSColor(kiwiHex: "#33669980").kiwiRGBA)
        #expect(c.hexString() == "#33669980")
    }
}
