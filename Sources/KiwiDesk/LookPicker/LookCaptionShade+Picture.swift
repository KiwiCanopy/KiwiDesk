import CoreGraphics
import SwiftUI

/// A picture under its caption's shade (#3976): read once, and
/// shaded once in its own pixels, which dithers as the backdrop does
/// (#3965); a gradient laid over it live shows bands.
extension LookCaptionShade {
    /// What `image` needs once it fills the screen, centred, as the
    /// backdrop crops it.
    static func measured(
        _ image: CGImage,
        in seat: LookCaptionSeat,
        onLight: Bool? = nil
    ) -> LookCaptionShade? {
        guard let cells = cells(image, in: seat) else { return nil }
        return fitting(cells, onLight: onLight)
    }

    /// A cell's side in points, a small letter's stroke.
    private static let cell: CGFloat = 2

    static func cells(
        _ image: CGImage,
        in seat: LookCaptionSeat
    ) -> [LookCaptionCell]? {
        let text = seat.text
        let columns = Int((text.width / cell).rounded(.up))
        let rows = Int((text.height / cell).rounded(.up))
        guard columns > 0, rows > 0,
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil,
                width: columns,
                height: rows,
                bitsPerComponent: 8,
                bytesPerRow: columns * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ),
            let bytes = context.data?.assumingMemoryBound(to: UInt8.self)
        else { return nil }
        let placed = filling(image, seat.screen)
        // Core Graphics counts up from the bottom.
        let bottom = seat.screen.height - text.maxY
        context.interpolationQuality = .high
        context.scaleBy(
            x: CGFloat(columns) / text.width,
            y: CGFloat(rows) / text.height
        )
        context.translateBy(x: -text.minX, y: -bottom)
        context.draw(image, in: placed)
        // Near colours count as one: a picture has some hundred.
        var counts: [SIMD4<UInt8>: Int] = [:]
        for index in 0..<rows * columns {
            let at = index * 4
            let point = CGPoint(
                x: text.minX + (CGFloat(index % columns) + 0.5) * cell,
                y: text.minY + (CGFloat(index / columns) + 0.5) * cell
            )
            guard let need = seat.need(at: point) else { continue }
            let share = seat.share(at: point)
            // The share in sixteenths, and which of the two needs.
            let zone =
                UInt8((share * 16).rounded(.down)) * 2
                + (need == nameContrast ? 1 : 0)
            let key = SIMD4(
                bytes[at] >> 3,
                bytes[at + 1] >> 3,
                bytes[at + 2] >> 3,
                zone
            )
            counts[key, default: 0] += 1
        }
        // In one order, or the sums differ from run to run.
        let sorted = counts.sorted {
            ($0.key.w, $0.key.x, $0.key.y, $0.key.z)
                < ($1.key.w, $1.key.x, $1.key.y, $1.key.z)
        }
        return sorted.map { key, count in
            LookCaptionCell(
                color: SIMD3(Float(key.x), Float(key.y), Float(key.z)) / 31,
                contrast: key.w & 1 == 1 ? nameContrast : lineContrast,
                share: Float(key.w >> 1) / 16,
                count: count
            )
        }
    }

    /// Where `image` lies once it fills `screen`, in its points.
    private static func filling(_ image: CGImage, _ screen: CGSize) -> CGRect {
        let size = CGSize(width: image.width, height: image.height)
        let scale = max(screen.width / size.width, screen.height / size.height)
        let shown = CGSize(
            width: size.width * scale,
            height: size.height * scale
        )
        return CGRect(
            x: (screen.width - shown.width) / 2,
            y: (screen.height - shown.height) / 2,
            width: shown.width,
            height: shown.height
        )
    }

    /// `image` with the shade in it, `image` itself where it needs
    /// none, nil where it cannot be drawn.
    func baked(into image: CGImage, in seat: LookCaptionSeat) -> CGImage? {
        guard strength > 0 else { return image }
        // A photo keeps its wide colours, in the one wide space whose
        // curve is sRGB's, which the strength was measured on.
        let wide = image.colorSpace?.isWideGamutRGB == true
        guard
            let space = CGColorSpace(
                name: wide ? CGColorSpace.displayP3 : CGColorSpace.sRGB
            ),
            let whole = CGContext(
                data: nil,
                width: image.width,
                height: image.height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ),
            let bytes = whole.data?.assumingMemoryBound(to: UInt8.self)
        else { return nil }
        let all = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        whole.draw(image, in: all)
        let placed = Self.filling(image, seat.screen)
        let scale = CGFloat(image.width) / placed.width
        let ellipse = seat.ellipse
            .offsetBy(dx: -placed.minX, dy: -placed.minY)
            .applying(CGAffineTransform(scaleX: scale, y: scale))
        let area = ellipse.integral.intersection(all)
        guard !area.isEmpty else { return image }
        let columns = Int(area.minX)..<Int(area.maxX)
        var row = [Float](repeating: 1, count: image.width * 4)
        for y in Int(area.minY)..<Int(area.maxY) {
            let line = bytes + y * whole.bytesPerRow
            for index in row.indices { row[index] = Float(line[index]) / 255 }
            let down = Float(
                (CGFloat(y) + 0.5 - ellipse.midY) * 2 / ellipse.height
            )
            for x in columns {
                let across = Float(
                    (CGFloat(x) + 0.5 - ellipse.midX) * 2 / ellipse.width
                )
                let distance = (across * across + down * down).squareRoot()
                guard distance < 1 else { continue }
                let at = x * 4
                let color = over(
                    SIMD3(row[at], row[at + 1], row[at + 2]),
                    share: LookCaptionSeat.share(at: distance)
                )
                row[at] = color.x
                row[at + 1] = color.y
                row[at + 2] = color.z
            }
            LookWallpaperDither.copy(row, into: line, line: y)
        }
        return whole.makeImage()
    }
}

/// The same shade over a backdrop still drawn live.
struct LookCaptionShadeView: View {
    let shade: LookCaptionShade
    let seat: LookCaptionSeat

    var body: some View {
        let ellipse = seat.ellipse
        if shade.strength > 0 {
            EllipticalGradient(stops: stops)
                .frame(width: ellipse.width, height: ellipse.height)
                .position(x: ellipse.midX, y: ellipse.midY)
                .blendMode(shade.onLight ? .screen : .multiply)
        }
    }

    private var stops: [Gradient.Stop] {
        let none = SIMD3<Float>(repeating: shade.onLight ? 0 : 1)
        return (0...16).map { step in
            let distance = Float(step) / 16
            let color = shade.over(
                none,
                share: LookCaptionSeat.share(at: distance)
            )
            return .init(
                color: Color(
                    .sRGB,
                    red: Double(color.x),
                    green: Double(color.y),
                    blue: Double(color.z)
                ),
                location: CGFloat(distance)
            )
        }
    }
}
