import AppKit
import SwiftUI

/// Turns a picture's colours by as far as a look's focus colour
/// stands from the one they were mixed for, so the picture follows
/// the look. In doubles: a round trip through a hex would step a
/// long dark fade.
struct LookAccentTurn {
    private let cosine: Double
    private let sine: Double

    init(from reference: String, to accent: String) {
        let angle = 2 * .pi * (Self.hue(accent) - Self.hue(reference))
        cosine = cos(angle)
        sine = sin(angle)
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
        // `HexColor.turned`'s matrix: a grey of the colour's luma,
        // its distance from that, and the distance a quarter turn on.
        let grey = 0.2126 * red + 0.7152 * green + 0.0722 * blue
        func channel(_ own: Double, _ ahead: Double) -> Double {
            let value = grey + (own - grey) * cosine + ahead * sine
            return min(max(value / 255, 0), 1)
        }
        return (
            red: channel(
                red,
                -0.213 * red - 0.715 * green + 0.928 * blue
            ),
            green: channel(
                green,
                0.143 * red + 0.140 * green - 0.283 * blue
            ),
            blue: channel(
                blue,
                -0.787 * red + 0.715 * green + 0.072 * blue
            )
        )
    }

    /// 0...1, as HSB has it.
    private static func hue(_ hex: String) -> Double {
        let own = NSColor(Color(kiwiHex: hex)).usingColorSpace(.sRGB)
        return Double(own?.hueComponent ?? 0)
    }
}
