import CoreGraphics

/// Takes a 16-bit drawing to the 8 bits of a wallpaper file (#3925)
/// and of the look picker's smooth backdrop (#3965): a dark gradient
/// across a full screen has fewer 8-bit levels than pixels, so plain
/// rounding shows as bands. The pattern is fixed, since one drawing
/// must give one library file.
enum LookWallpaperDither {
    /// Copies `strip`, a 16-bit bitmap, into the 8-bit `whole` with
    /// the strip's lowest row at `row` from the bottom; rows past the
    /// top are left out. Both are `bitmap(_:rows:bits:)`'s.
    static func copy(
        _ strip: CGContext,
        into whole: CGContext,
        at row: Int
    ) {
        guard let from = strip.data, let to = whole.data,
            strip.width == whole.width
        else { return }
        let source = from.assumingMemoryBound(to: UInt16.self)
        let target = to.assumingMemoryBound(to: UInt8.self)
        let width = whole.width
        // Memory runs from the top row down, Core Graphics upward.
        let top = whole.height - row - strip.height
        for line in max(0, -top)..<strip.height {
            let y = top + line
            let read = source + line * strip.bytesPerRow / 2
            let write = target + y * whole.bytesPerRow
            for x in 0..<width {
                let lift = lifts[(y & 7) << 3 | (x & 7)]
                let pixel = x * 4
                for channel in pixel..<pixel + 3 {
                    write[channel] = level(read[channel], lift)
                }
                write[pixel + 3] = .max
            }
        }
    }

    /// Dithers `row`, RGBA floats from 0 to 1, into 8-bit `write`, the
    /// picture's row `line` from the top.
    static func copy(
        _ row: [Float],
        into write: UnsafeMutablePointer<UInt8>,
        line: Int
    ) {
        row.withUnsafeBufferPointer { read in
            for x in 0..<read.count / 4 {
                let lift = lifts[(line & 7) << 3 | (x & 7)]
                let pixel = x * 4
                for channel in pixel..<pixel + 3 {
                    let value = min(max(read[channel], 0), 1) * 65_535
                    write[channel] = level(UInt16(value.rounded()), lift)
                }
                write[pixel + 3] = .max
            }
        }
    }

    /// The 8-bit level of `value`, lifted before it is cut off: 257
    /// steps to a level, so a colour that is one stays it everywhere.
    static func level(_ value: UInt16, _ lift: Int) -> UInt8 {
        UInt8((Int(value) + lift) / 257)
    }

    /// An 8 by 8 ordered (Bayer) pattern of lifts from 2 to 254, evenly
    /// spread. Random noise would hide bands as well and compress
    /// worse, and the file may sync.
    static let lifts: [Int] = (0..<64).map { index in
        let (x, y) = (index & 7, index >> 3)
        let rank = (0..<3).reduce(0) { rank, bit in
            let pair = ((x ^ y) >> bit & 1) << 1 | (y >> bit & 1)
            return rank << 2 | pair
        }
        return (2 * rank + 1) * 257 / 128
    }
}
