import Testing

@testable import KiwiDeskCore

/// The colours a look's background derives (#3925).
@Suite("Hex colour tints")
struct HexColorTintTests {
    private static let inks = [
        "#8FD14F", "#FF9FB2", "#5B9BFF", "#7AA2F7", "#4FC3F7",
    ]

    @Test("a turned colour keeps its luma and changes its hue")
    func turningKeepsTheLuma() throws {
        for ink in Self.inks {
            let before = try #require(ColorVision.luma(ink))
            for degrees in [-40.0, 42] {
                let turned = HexColor.turned(ink, by: degrees)
                let after = try #require(ColorVision.luma(turned))
                #expect(abs(after - before) < 0.06, "\(ink) \(turned)")
                #expect(turned != ink)
            }
            #expect(HexColor.turned(ink, by: 0) == ink)
        }
    }

    @Test("a positive turn runs red, green, blue")
    func turnDirection() throws {
        let green = try #require(
            HexColor.parse(HexColor.turned("#C04040", by: 120))
        )
        #expect(green.green > max(green.red, green.blue))
        let blue = try #require(
            HexColor.parse(HexColor.turned("#C04040", by: -120))
        )
        #expect(blue.blue > max(blue.red, blue.green))
    }

    @Test("a tint gives a grey the hue at the grey's luma")
    func tintKeepsTheLuma() throws {
        for ink in Self.inks {
            let tinted = HexColor.tinted("#2C2C2E", toward: ink, 0.3)
            let after = try #require(ColorVision.luma(tinted))
            let before = try #require(ColorVision.luma("#2C2C2E"))
            #expect(abs(after - before) < 0.03, "\(tinted)")
            #expect(try #require(HexColor.saturation(tinted)) > 0.2)
        }
        #expect(HexColor.tinted("#2C2C2E", toward: "#808080", 1) == "#2C2C2E")
    }

    @Test("saturation is a colour's distance from grey")
    func saturation() {
        #expect(HexColor.saturation("#000000") == 0)
        #expect(HexColor.saturation("#777777") == 0)
        #expect(HexColor.saturation("#FF0000") == 1)
        #expect(HexColor.saturation("none") == nil)
    }

    @Test("an unreadable colour comes back as it was")
    func unreadable() {
        #expect(HexColor.turned("none", by: 40) == "none")
        #expect(HexColor.tinted("none", toward: "#FF0000", 1) == "none")
        #expect(HexColor.tinted("#123456", toward: "none", 1) == "#123456")
    }
}
