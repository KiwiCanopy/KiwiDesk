import SwiftUI

/// One falling petal's own shape (owner, 2026-12-18): the notched
/// cherry petal, each one a little uneven, foreshortened and curled,
/// so the fall reads as loose petals and not as stamps of one.
struct SakuraPetal {
    /// The left and right width, the notch's depth and its offset,
    /// the tip's height and the right tip's height against it, the
    /// width seen edge-on, the curl, and the turn and size added to
    /// the petal's own.
    let wl, wr, notch, noff, tip, tilt, fore, curl: CGFloat
    let turn: Double
    let size: CGFloat

    /// The ten values in the order the properties name them.
    init(_ v: [CGFloat]) {
        (wl, wr, notch, noff, tip) = (v[0], v[1], v[2], v[3], v[4])
        (tilt, fore, curl) = (v[5], v[6], v[7])
        (turn, size) = (Double(v[8]), v[9])
    }

    /// The petal, `r` long, pointing up from its foot at the origin,
    /// as a polygon fine enough to carry the curl.
    func path(_ r: CGFloat) -> Path {
        let left = CGPoint(x: -r * 0.12 * wl + r * noff, y: -r * tip)
        let right = CGPoint(
            x: r * 0.12 * wr + r * noff,
            y: -r * tip * tilt
        )
        var points = Self.cubic(
            .zero,
            CGPoint(x: -r * 0.34 * wl, y: -r * 0.28),
            CGPoint(x: -r * 0.66 * wl, y: -r * 0.86),
            left
        )
        points += Self.quadratic(
            left,
            CGPoint(x: r * noff, y: -r * (tip - notch)),
            right
        )
        .dropFirst()
        points += Self.cubic(
            right,
            CGPoint(x: r * 0.66 * wr, y: -r * 0.86),
            CGPoint(x: r * 0.34 * wr, y: -r * 0.28),
            .zero
        )
        .dropFirst()
        let bent = points.map { point in
            let height = point.y / r
            return CGPoint(
                x: point.x * fore + curl * r * height * height,
                y: point.y
            )
        }
        return Path { $0.addLines(bent) }
    }

    private static func cubic(
        _ a: CGPoint,
        _ b: CGPoint,
        _ c: CGPoint,
        _ d: CGPoint
    ) -> [CGPoint] {
        (0...24).map { step in
            let k = CGFloat(step) / 24
            let j = 1 - k
            let (p, q, s, t) = (
                j * j * j, 3 * j * j * k, 3 * j * k * k, k * k * k
            )
            return CGPoint(
                x: p * a.x + q * b.x + s * c.x + t * d.x,
                y: p * a.y + q * b.y + s * c.y + t * d.y
            )
        }
    }

    private static func quadratic(
        _ a: CGPoint,
        _ b: CGPoint,
        _ c: CGPoint
    ) -> [CGPoint] {
        (0...12).map { step in
            let k = CGFloat(step) / 12
            let j = 1 - k
            return CGPoint(
                x: j * j * a.x + 2 * j * k * b.x + k * k * c.x,
                y: j * j * a.y + 2 * j * k * b.y + k * k * c.y
            )
        }
    }
}
