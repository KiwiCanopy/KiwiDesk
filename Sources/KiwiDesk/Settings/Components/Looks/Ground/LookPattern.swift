import KiwiDeskCore
import SwiftUI

/// The drawn ground of a shipped look (#3927): one pattern each,
/// showing what the look is like. Decoration only: nothing on it
/// carries meaning, and its colours are the look's own.
enum LookPattern: String, CaseIterable {
    case glass = "Glass"
    case kiwi11 = "Kiwi 11"
    case kiwiOS09 = "KiwiOS 09"
    case tiler = "Tiler"
    case pill = "Pill"
    case sakura = "Sakura"

    /// A bundled look's pattern. Ask only for a look taken from the
    /// bundled ones: a hand-edited library may hold a saved look of
    /// the same name.
    init?(bundled look: ShelfLook) {
        self.init(rawValue: look.name)
    }

    /// The pattern of the bundled look `settings` wears unchanged.
    init?(wornBy settings: TilingSettings, among bundled: [ShelfLook]) {
        guard let look = bundled.first(where: { $0.isApplied(to: settings) })
        else { return nil }
        self.init(bundled: look)
    }

    /// Whether the pattern stands on a light ground, so what lies
    /// over it takes dark ink (KiwiOS 09, owner 2026-12-15).
    var isLight: Bool { self == .kiwiOS09 }

    /// Whether the look picker's caption needs a shade of its own:
    /// Kiwi 11's white core stands right behind it.
    var shadesCaption: Bool { self == .kiwi11 }

    /// That shade, in the pattern's own colours.
    func captionShade(_ inks: LookGroundInks) -> LookCaptionShade? {
        shadesCaption ? RisingKiwi.captionShade(inks) : nil
    }

    /// The pattern's own ground with nothing drawn on it.
    func quiet(_ inks: LookGroundInks) -> String {
        switch self {
        case .kiwiOS09: WinkingKiwi.quiet(inks)
        case .sakura: inks.duskHex(0.28)
        case .kiwi11: RisingKiwi.quiet(inks)
        case .glass: inks.coolHex(0.16)
        case .tiler, .pill: inks.base
        }
    }

    func draw(with pen: LookPatternPen) {
        switch self {
        case .glass: pen.glass()
        case .kiwi11: pen.kiwi11()
        case .kiwiOS09: pen.kiwiOS09()
        case .tiler: pen.tiler()
        case .pill: pen.pill()
        case .sakura: pen.sakura()
        }
    }
}

/// The look picker's shade behind its caption, from its middle
/// outward.
struct LookCaptionShade {
    let stops: [Gradient.Stop]
    var blend = BlendMode.normal
    /// Its widest, on a screen of a size.
    var widest: (CGSize) -> CGFloat = { _ in .infinity }

    /// `ink` at `share`, thinning to nothing.
    static func veil(_ ink: Color, share: Double) -> LookCaptionShade {
        LookCaptionShade(stops: [
            .init(color: ink.opacity(share), location: 0),
            .init(color: ink.opacity(share * 0.8), location: 0.5),
            .init(color: ink.opacity(0), location: 1),
        ])
    }
}

/// What a pattern draws with: the canvas, its size and the look's
/// inks. Each pattern is an extension in its own file.
struct LookPatternPen {
    let context: GraphicsContext
    let size: CGSize
    let inks: LookGroundInks
    let stage: LookGround.Stage

    var w: CGFloat { size.width }
    var h: CGFloat { size.height }
    /// The patterns' one unit: a hundredth of the height, so a tile
    /// and a full screen draw the same picture, less on a portrait
    /// screen, where the width bounds it.
    var u: CGFloat { min(size.height, size.width * 0.9) / 100 }

    /// The stroke round a sheet, pane or capsule. A tile's share of the
    /// height would draw a full screen's as a bar 15 pixels wide.
    var line: CGFloat { Self.line(u: u) }

    static func line(u: CGFloat) -> CGFloat {
        min(max(0.6, u * 0.7), max(1, u * 0.2))
    }

    var accent: Color { Color(kiwiHex: inks.accent) }
    var second: Color { Color(kiwiHex: inks.second) }

    func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x * w, y: y * h)
    }
}

/// A fixed sequence, so a pattern draws the same picture every time
/// (`LookGroundTests` ▸ `patternsDraw`).
struct LookPatternDice {
    private var state: UInt64

    init(_ seed: UInt64) { state = seed }

    mutating func roll(_ range: ClosedRange<Double>) -> Double {
        state = state &* 6_364_136_223_846_793_005
        state = state &+ 1_442_695_040_888_963_407
        let unit = Double(state >> 33) / Double(UInt64(1) << 31)
        let span = range.upperBound - range.lowerBound
        return range.lowerBound + unit * span
    }
}
