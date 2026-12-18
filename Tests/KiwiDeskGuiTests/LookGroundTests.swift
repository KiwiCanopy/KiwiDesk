import AppKit
import Foundation
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A look's ground (#3927): a shipped look draws its own pattern,
/// every other look the light in its focus colour, and the focus
/// ring reads on both.
@Suite("Look ground")
@MainActor
struct LookGroundTests {
    private static let shipped = LookCatalog.bundled(
        sizes: [CGSize(width: 1512, height: 982)]
    )

    private static func settings(_ look: ShelfLook) -> TilingSettings {
        look.painted(over: TilingSettings())
    }

    @Test("every shipped look has a pattern, and no pattern is spare")
    func patternsAreTheShippedLooks() {
        #expect(
            Set(LookPattern.allCases.map(\.rawValue))
                == Set(LookCatalog.bundledNames)
        )
    }

    /// A saved look shares a shape or colours with a shipped one, and
    /// the unsaved worn look may even carry its name.
    @Test("only a shipped look's card takes a pattern")
    func onlyShippedTakesOne() throws {
        let glass = try #require(Self.shipped.first)
        let of = { LookPickerEntry(look: glass, kind: $0).pattern }
        #expect(of(.bundled) == .glass)
        #expect(of(.saved) == nil)
        #expect(of(.current) == nil)
        for look in Self.shipped {
            let entry = LookPickerEntry(look: look, kind: .bundled)
            #expect(
                entry.standsOnLight(nil, over: TilingSettings())
                    == (look.name == "KiwiOS 09")
            )
        }
    }

    /// The caption and the side windows pick their ink by `isLight`,
    /// so a palette change that darkens the shelf must move it.
    @Test("a pattern is light exactly where its shelf is")
    func lightMatchesTheShelf() throws {
        var light = 0
        for look in Self.shipped {
            let pattern = try #require(LookPattern(rawValue: look.name))
            let fill = Self.settings(look).kiwishelf.fillColor
            let luminance = try #require(ColorVision.luminance(fill))
            #expect(
                pattern.isLight == (luminance > LookGroundInks.lightShelf),
                "\(look.name)"
            )
            light += pattern.isLight ? 1 : 0
        }
        #expect(light == 1)
    }

    /// Measured on the drawn plate without the ring's own glow: every
    /// shipped look, and a saved look in each bundled palette.
    @Test("the ring reads on the ground drawn beside it")
    func ringReadsOnTheGround() throws {
        var worn = Self.shipped.map {
            ($0.name, Self.settings($0), LookPattern(bundled: $0))
        }
        let shape = try #require(Self.shipped.first)
        for palette in PaletteCatalog.bundled() {
            let look = ShelfLook(
                name: palette.name,
                style: shape.style,
                colors: palette.paintedColors
            )
            worn.append(("saved " + look.name, Self.settings(look), nil))
        }
        #expect(worn.count > Self.shipped.count)
        for (name, settings, pattern) in worn {
            for size in [LookPlate.Size.tile, .gallery] {
                let low = try LookRingProbe.lowestContrast(
                    settings,
                    pattern,
                    size
                )
                if low < 3 { Issue.record("\(name), \(size): \(low)") }
            }
        }
    }

    /// A Fill with no colour keeps a hidden hue; the ground is the
    /// night, not that hue (#2569 ▸ "No Colour").
    @Test("a Fill with no colour leaves the night")
    func noFillIsNight() {
        var settings = TilingSettings()
        settings.kiwishelf.fillColor = "#2E5A8800"
        #expect(LookGroundInks(settings).base == LookGroundInks.night)
        settings.kiwishelf.fillColor = "#2E5A88B3"
        #expect(LookGroundInks(settings).base == "#2E5A88")
    }

    /// The Shared look prompt draws settings, not looks, so it asks
    /// which bundled look they wear: all of it, colours included.
    @Test("settings wearing a bundled look unchanged take its pattern")
    func wornTakesThePattern() throws {
        for look in Self.shipped {
            var settings = Self.settings(look)
            let of = { LookPattern(wornBy: settings, among: Self.shipped) }
            #expect(of() == LookPattern(bundled: look))
            settings.borderStyle.focusedColor = "#123456"
            #expect(of() == nil)
            settings = Self.settings(look)
            settings.borderStyle.sheen =
                settings.borderStyle.sheen == 0 ? 1 : 0
            #expect(of() == nil)
        }
    }

    /// The mixes need a hex and the windows a colour: one night.
    @Test("the inks' night is the theme's token")
    func nightIsTheToken() throws {
        let token = try #require(
            NSColor(SettingsTheme.lookGround).usingColorSpace(.sRGB)
        )
        let hex = [
            token.redComponent, token.greenComponent, token.blueComponent,
        ]
        .map { String(format: "%02X", Int(($0 * 255).rounded())) }
        .joined()
        #expect("#" + hex == LookGroundInks.night)
    }

    /// One look's inks for all six, so only the drawing can differ;
    /// another focus colour changes each, with no light behind it to
    /// do so for the pattern.
    @Test("each pattern draws its own picture in the look's colours")
    func patternsDraw() throws {
        let look = try #require(Self.shipped.first)
        var settings = Self.settings(look)
        let inks = LookGroundInks(settings)
        settings.borderStyle.focusedColor = "#B030C0"
        let other = LookGroundInks(settings)
        var seen: [[UInt8]] = []
        for pattern in LookPattern.allCases {
            let drawn = try Self.drawing(pattern, inks)
            let again = try Self.drawing(pattern, inks)
            #expect(Self.differing(drawn, again) == 0, "\(pattern)")
            let recoloured = try Self.drawing(pattern, other)
            #expect(Self.differing(drawn, recoloured) > 500, "\(pattern)")
            for earlier in seen {
                #expect(Self.differing(drawn, earlier) > 500, "\(pattern)")
            }
            seen.append(drawn)
        }
        #expect(seen.count == LookCatalog.bundledNames.count)
    }

    /// The ground hands its pattern the look's own inks.
    @Test("a shipped look's ground carries its pattern")
    func groundCarriesThePattern() throws {
        for look in Self.shipped {
            let pattern = LookPattern(bundled: look)
            var settings = Self.settings(look)
            let drawn = try Self.pixels(settings, pattern)
            let plain = try Self.pixels(settings, nil)
            #expect(Self.differing(drawn, plain) > 500, "\(look.name)")
            settings.borderStyle.focusedColor = "#B030C0"
            let recoloured = try Self.pixels(settings, pattern)
            #expect(Self.differing(drawn, recoloured) > 500, "\(look.name)")
        }
    }

    /// The shelf colour sinks toward the night across the picture,
    /// read in the corner both lights miss.
    @Test("the ground sinks from the shelf colour toward the night")
    func groundSinks() throws {
        var settings = TilingSettings()
        settings.kiwishelf.fillColor = "#2E5A88"
        let inks = LookGroundInks(settings)
        let image = try LookRingProbe.bitmap(
            LookGround(settings: settings, pattern: nil)
                .frame(width: 160, height: 100),
            scale: 1
        )
        let corner = LookRingProbe.hex(image, 158, 1)
        for flat in [inks.base, inks.deep] {
            let a = try #require(ColorVision.luma(corner))
            let b = try #require(ColorVision.luma(flat))
            #expect(abs(a - b) > 0.02, "\(corner) against \(flat)")
        }
        #expect(inks.deep != LookGroundInks.night)
    }

    /// The picker's card keeps its ground plain, its pattern standing
    /// behind it (owner 2026-12-15); a light look's stays light.
    @Test("the picker's card draws no pattern")
    func cardIsPlain() throws {
        for look in Self.shipped {
            let pattern = try #require(LookPattern(bundled: look))
            let settings = Self.settings(look)
            let card = {
                try Self.pixels(settings, pattern, .card(onLight: $0))
            }
            let plain = { try Self.pixels(settings, nil, .card(onLight: $0)) }
            let drawn = try Self.pixels(settings, pattern)
            for light in [false, true] {
                let card = try card(light)
                #expect(Self.differing(card, drawn) > 500, "\(look.name)")
                #expect(
                    Self.differing(card, try plain(light)) == 0,
                    "\(look.name)"
                )
            }
        }
    }

    /// The compiler makes each host name a pattern; this holds the
    /// ones drawing a bundled look to naming its own.
    @Test("every host of a shipped look hands its pattern on")
    func hostsPassThePattern() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        let looks = "Settings/Components/Looks/"
        let worn = "Pattern:LookPattern(wornBy:"
        let hosts = [
            looks + "LooksShelf.swift": [
                "pattern:LookPattern(bundled:look)",
                "look,pattern:nil,caption:look.author",
                "look:look,pattern:pattern,",
            ],
            looks + "LookTile.swift": ["pattern:pattern,"],
            looks + "LookPlate.swift": [
                "pattern:pattern)", "settings:barSettings,",
            ],
            looks + "SharedLookSection+Choice.swift": [
                "own" + worn + "draft,among:bundled)",
                "shared" + worn + "shared,among:bundled)",
            ],
            looks + "LookShareSheet.swift": [
                "request.own,pattern:request.ownPattern",
                "request.shared,pattern:request.sharedPattern",
                "spaceLabels:request.spaceLabels,pattern:pattern)",
            ],
            "Settings/Components/Simple/SimpleLookCard.swift": [
                "pattern:LookPattern(bundled:look)",
                "tile(look,id:entry.id,pattern:nil)",
                "look:look,pattern:pattern,",
            ],
            "Onboarding/OnboardingLooksRows.swift": [
                "pattern:LookPattern(bundled:look)"
            ],
            "LookPicker/LookPickerBackdrop.swift": [
                "pattern:entry?.pattern",
                "shade:grounds.shade(of:under,over:model.settings)",
                "shade:grounds.shade(of:model.selected,over:model.settings)",
            ],
            "LookPicker/LookPickerRow.swift": [
                "onLight:onLight(model.cards[index])",
                "entry.standsOnLight(pictures.picture(of:entry,",
                "onLight:onLight,",
            ],
            "LookPicker/LookCardScene.swift": [
                "pattern:nil,stage:.card(onLight:onLight)"
            ],
            "LookPicker/LookPickerCaption.swift": [
                "picture?.caption??grounds.shade(of:entry,over:settings)",
                "entry?.standsOnLight(picture,over:settings)==true",
            ],
        ]
        for (file, needles) in hosts {
            let source = try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            )
            .filter { !$0.isWhitespace }
            for needle in needles {
                #expect(source.contains(needle), "\(file): \(needle)")
            }
        }
    }

    private static func pixels(
        _ settings: TilingSettings,
        _ pattern: LookPattern?,
        _ stage: LookGround.Stage = .plate
    ) throws -> [UInt8] {
        try bytes(
            LookGround(settings: settings, pattern: pattern, stage: stage)
        )
    }

    /// The pattern alone, with no light behind it.
    private static func drawing(
        _ pattern: LookPattern,
        _ inks: LookGroundInks
    ) throws -> [UInt8] {
        try bytes(
            Canvas { context, size in
                pattern.draw(
                    with: LookPatternPen(
                        context: context,
                        size: size,
                        inks: inks,
                        stage: .plate
                    )
                )
            }
        )
    }

    private static func bytes(_ view: some View) throws -> [UInt8] {
        let image = try LookRingProbe.bitmap(
            view.frame(width: 160, height: 72),
            scale: 1
        )
        let data = try #require(image.bitmapData)
        return Array(
            UnsafeBufferPointer(
                start: data,
                count: image.bytesPerRow * image.pixelsHigh
            )
        )
    }

    /// Bytes more than 4 levels apart: one picture drawn twice may
    /// differ by a level or two, by what the process drew before.
    private static func differing(_ a: [UInt8], _ b: [UInt8]) -> Int {
        guard a.count == b.count else { return .max }
        return zip(a, b).count { abs(Int($0) - Int($1)) > 4 }
    }
}
