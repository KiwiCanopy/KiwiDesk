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

    /// One per falling petal, in `SakuraBranch.falling`'s order.
    static let shapes: [SakuraPetal] = rows.map(SakuraPetal.init)

    private init(
        _ row: (
            CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat,
            CGFloat, CGFloat, Double, CGFloat
        )
    ) {
        (wl, wr, notch, noff, tip, tilt, fore, curl, turn, size) = row
    }

    private static let rows:
        [(
            CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat,
            CGFloat, CGFloat, Double, CGFloat
        )] = [
            (
                0.875, 0.984, 0.251, 0.045, 1.051, 0.988, 0.683, 0.009, -11.08,
                0.990
            ),
            (
                1.029, 0.893, 0.303, 0.093, 0.993, 1.029, 0.915, -0.073, -5.58,
                1.042
            ),
            (
                0.876, 1.041, 0.093, 0.047, 1.024, 0.980, 0.755, 0.017, -12.06,
                1.007
            ),
            (
                1.169, 0.985, 0.238, 0.052, 0.937, 0.926, 0.761, -0.100, -3.11,
                1.086
            ),
            (
                1.162, 1.131, 0.241, -0.060, 0.963, 1.038, 0.681, -0.128,
                -8.80, 1.087
            ),
            (
                1.133, 0.947, 0.257, 0.099, 0.959, 1.047, 0.867, -0.089, -4.00,
                1.055
            ),
            (
                1.074, 1.141, 0.052, 0.097, 1.071, 0.922, 0.681, 0.080, -8.24,
                1.104
            ),
            (
                0.911, 1.029, 0.305, 0.035, 0.996, 0.966, 0.945, 0.132, 6.71,
                0.945
            ),
            (
                0.870, 1.111, 0.280, -0.025, 0.951, 0.946, 0.968, -0.075,
                -7.87, 1.078
            ),
            (
                0.922, 0.986, 0.192, -0.088, 1.000, 1.080, 0.777, 0.005, 7.65,
                0.989
            ),
            (
                1.153, 0.961, 0.265, -0.055, 0.996, 0.960, 0.785, -0.112,
                -2.20, 0.960
            ),
            (
                1.115, 0.899, 0.297, -0.001, 0.977, 1.021, 0.933, -0.081,
                -2.07, 0.941
            ),
            (
                0.993, 1.058, 0.212, 0.044, 1.088, 1.044, 0.936, -0.074, -1.19,
                0.976
            ),
            (
                0.835, 1.129, 0.239, -0.106, 1.011, 0.954, 0.651, 0.093, -5.24,
                1.022
            ),
        ]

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
