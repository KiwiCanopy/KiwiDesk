import AppKit

/// Where two drawings differ (#4478). Equal rows are passed over with
/// `memcmp`: a loop over every pixel of a screen takes seconds in a
/// debug build.
extension LookRingProbe {
    /// The points where a colour channel differs by more than `levels`,
    /// row by row; one point off the picture when the two are not the
    /// same shape.
    static func changed(
        _ a: NSBitmapImageRep,
        _ b: NSBitmapImageRep,
        past levels: Int
    ) -> [CGPoint] {
        guard let x = a.bitmapData, let y = b.bitmapData,
            a.bytesPerRow == b.bytesPerRow, a.pixelsHigh == b.pixelsHigh,
            a.pixelsWide == b.pixelsWide, a.bitsPerPixel == b.bitsPerPixel
        else { return [CGPoint(x: -1, y: -1)] }
        let step = a.bitsPerPixel / 8
        let (wide, high, stride) = (a.pixelsWide, a.pixelsHigh, a.bytesPerRow)
        var out: [CGPoint] = []
        var row = 0
        while row < high {
            let (p, q) = (x + row * stride, y + row * stride)
            if memcmp(p, q, wide * step) != 0 {
                var column = 0
                while column < wide {
                    let at = column * step
                    if abs(Int(p[at]) - Int(q[at])) > levels
                        || abs(Int(p[at + 1]) - Int(q[at + 1])) > levels
                        || abs(Int(p[at + 2]) - Int(q[at + 2])) > levels
                    {
                        out.append(CGPoint(x: column, y: row))
                    }
                    column += 1
                }
            }
            row += 1
        }
        return out
    }

    /// The most any byte of `a` differs from its twin in `b`, which
    /// is as long.
    static func worstGap(_ a: Data, _ b: Data) -> Int {
        precondition(a.count == b.count)
        let block = 4096
        return a.withUnsafeBytes { (p: UnsafeRawBufferPointer) in
            b.withUnsafeBytes { (q: UnsafeRawBufferPointer) in
                guard let x = p.baseAddress, let y = q.baseAddress
                else { return 0 }
                var (worst, from) = (0, 0)
                while from < p.count {
                    let end = min(from + block, p.count)
                    if memcmp(x + from, y + from, end - from) != 0 {
                        var at = from
                        while at < end {
                            worst = max(worst, abs(Int(p[at]) - Int(q[at])))
                            at += 1
                        }
                    }
                    from = end
                }
                return worst
            }
        }
    }
}
