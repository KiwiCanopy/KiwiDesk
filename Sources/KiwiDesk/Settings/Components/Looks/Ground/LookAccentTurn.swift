import AppKit
import KiwiDeskCore
import SwiftUI

/// Turns a picture's colours by as far as a look's focus colour
/// stands from the one they were mixed for, so the picture follows
/// the look. In doubles: a round trip through a hex would step a
/// long dark fade.
struct LookAccentTurn {
    private let radians: Double

    init(from reference: String, to accent: String) {
        radians = 2 * .pi * (Self.hue(accent) - Self.hue(reference))
    }

    /// The channels run 0...255.
    func color(
        _ red: Double,
        _ green: Double,
        _ blue: Double,
        _ opacity: Double = 1
    ) -> Color {
        let c = turned(red, green, blue)
        return Color(
            .sRGB,
            red: c.red,
            green: c.green,
            blue: c.blue,
            opacity: opacity
        )
    }

    func hex(_ red: Double, _ green: Double, _ blue: Double) -> String {
        let c = turned(red, green, blue)
        return "#"
            + [c.red, c.green, c.blue].map {
                String(format: "%02X", Int(($0 * 255).rounded()))
            }
            .joined()
    }

    private func turned(
        _ red: Double,
        _ green: Double,
        _ blue: Double
    ) -> (red: Double, green: Double, blue: Double) {
        let out = HexColor.turned(red, green, blue, by: radians)
        func channel(_ value: Double) -> Double {
            min(max(value / 255, 0), 1)
        }
        return (channel(out.red), channel(out.green), channel(out.blue))
    }

    /// 0...1, as HSB has it.
    private static func hue(_ hex: String) -> Double {
        let own = NSColor(Color(kiwiHex: hex)).usingColorSpace(.sRGB)
        return Double(own?.hueComponent ?? 0)
    }
}
