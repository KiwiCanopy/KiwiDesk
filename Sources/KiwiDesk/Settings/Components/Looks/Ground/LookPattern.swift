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

/// What a pattern draws with: the canvas, its size and the look's
/// inks. Each pattern is an extension in its own file.
struct LookPatternPen {
    let context: GraphicsContext
    let size: CGSize
    let inks: LookGroundInks
    let stage: LookGround.Stage
    /// Whether the hidden window eggs are drawn (owner, 2026-12-18);
    /// off only for the tests that compare a picture without them.
    var eggs = true

    var w: CGFloat { size.width }
    var h: CGFloat { size.height }
    /// The patterns' one unit: a hundredth of the height, so a tile
    /// and a full screen draw the same picture, less on a portrait
    /// screen, where the width bounds it.
    var u: CGFloat { Self.unit(size) }

    /// `u` on a canvas of `size`.
    static func unit(_ size: CGSize) -> CGFloat {
        min(size.height, size.width * 0.9) / 100
    }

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
