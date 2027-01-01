import CoreGraphics
import KiwiDeskCore

/// Where one screen's Spaces stand in the Space overview (#4528):
/// stacked and centred at one scale, or grown until one of them fills
/// its own area. Points from the screen's top left, y down.
struct SpaceOverviewGeometry: Equatable {
    struct Slot: Equatable {
        /// The Space's area, from the screen's top left.
        let area: CGRect
        /// 0 as the Space is made, 1 once it has its place.
        let grow: Double
    }

    /// The room between two Spaces, with their names and without.
    static let namedGap: CGFloat = 38
    static let plainGap: CGFloat = 24

    let screen: CGSize
    let slots: [Slot]
    let gap: CGFloat
    /// The Space in the middle, between two of them mid-scroll.
    let offset: Double
    /// 1 where `zoomed` fills its area, 0 in the overview.
    let zoom: Double
    let zoomed: Int
    /// Points of the picture per point of the desk, at rest.
    let scale: CGFloat
    private let middles: [CGFloat]

    init(
        screen: CGSize,
        slots: [Slot],
        height: CGFloat,
        gap: CGFloat,
        offset: Double,
        zoom: Double,
        zoomed: Int
    ) {
        self.screen = screen
        self.slots = slots
        self.gap = gap
        self.offset = offset
        self.zoom = zoom
        self.zoomed = zoomed
        // One scale per screen: an area of a split keeps its size
        // beside the others.
        let union = slots.reduce(CGRect.null) { $0.union($1.area) }
        let tall = union.isNull || union.height <= 0 ? 1 : union.height
        scale = min(height, screen.height) / tall
        var middles: [CGFloat] = []
        var top: CGFloat = 0
        for slot in slots {
            let own = slot.area.height * scale * slot.grow
            middles.append(top + own / 2)
            top += own + gap * slot.grow
        }
        self.middles = middles
    }

    /// The stack's place at `offset`, straight between two middles.
    private func middle(at offset: Double) -> CGFloat {
        guard let first = middles.first, let last = middles.last else {
            return 0
        }
        let top = Double(middles.count - 1)
        if offset <= 0 { return first + offset * pitch(at: 0) }
        if offset >= top { return last + (offset - top) * pitch(at: top) }
        let index = Int(offset)
        let share = offset - Double(index)
        return middles[index]
            + (middles[index + 1] - middles[index]) * share
    }

    /// How far a finger moves the stack by one Space at `offset`.
    func pitch(at offset: Double) -> CGFloat {
        guard middles.count > 1 else {
            return (slots.first?.area.height ?? screen.height) * scale + gap
        }
        let index = min(max(Int(offset), 0), middles.count - 2)
        return max(middles[index + 1] - middles[index], 1)
    }

    /// The Space's rect at rest in the stack.
    private func resting(_ index: Int) -> CGRect {
        let area = slots[index].area
        let size = CGSize(
            width: area.width * scale,
            height: area.height * scale
        )
        let y = screen.height / 2 + middles[index] - middle(at: offset)
        return CGRect(
            x: (screen.width - size.width) / 2,
            y: y - size.height / 2,
            width: size.width,
            height: size.height
        )
    }

    /// How much larger than at rest everything is drawn.
    private var growth: CGFloat {
        1 + (1 / scale - 1) * zoom
    }

    /// Points of the picture per point of the desk, now.
    var drawnScale: CGFloat { scale * growth }

    /// `rect(_:in:pan:)` cut at the Space's top and bottom, as a
    /// vertical Scrolling row's end window is drawn.
    func cut(_ frame: CGRect, in index: Int, pan: Double) -> CGRect {
        Self.cut(rect(frame, in: index, pan: pan), to: rect(index))
    }

    static func cut(_ whole: CGRect, to area: CGRect) -> CGRect {
        let top = min(max(whole.minY, area.minY), area.maxY)
        let bottom = max(min(whole.maxY, area.maxY), top)
        return CGRect(
            x: whole.minX,
            y: top,
            width: whole.width,
            height: bottom - top
        )
    }

    /// Space `index`'s rect now: all of them grow about `zoomed`.
    func rect(_ index: Int) -> CGRect {
        let rest = resting(index)
        guard zoom != 0, slots.indices.contains(zoomed) else { return rest }
        let from = resting(zoomed)
        let to = slots[zoomed].area
        let x = from.midX + (to.midX - from.midX) * zoom
        let y = from.midY + (to.midY - from.midY) * zoom
        return CGRect(
            x: x + (rest.minX - from.midX) * growth,
            y: y + (rest.minY - from.midY) * growth,
            width: rest.width * growth,
            height: rest.height * growth
        )
    }

    /// `frame`, in the desk's points of Space `index`, its row panned
    /// by `pan`.
    func rect(_ frame: CGRect, in index: Int, pan: Double) -> CGRect {
        let space = rect(index)
        return CGRect(
            x: space.minX + (frame.minX - pan) * drawnScale,
            y: space.minY + frame.minY * drawnScale,
            width: frame.width * drawnScale,
            height: frame.height * drawnScale
        )
    }

    /// `frame` at rest from the Space's own top left: the same to the
    /// last bit wherever the stack is scrolled and as it grows.
    func local(_ frame: CGRect, pan: Double) -> CGRect {
        CGRect(
            x: (frame.minX - pan) * scale,
            y: frame.minY * scale,
            width: frame.width * scale,
            height: frame.height * scale
        )
    }

    /// The size of Space `index` at rest.
    func restSize(_ index: Int) -> CGSize {
        let size = slots[index].area.size
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    /// The desk frame a drawn `rect` stands for in Space `index`.
    func desk(_ rect: CGRect, in index: Int, pan: Double) -> CGRect {
        let space = self.rect(index)
        return CGRect(
            x: (rect.minX - space.minX) / drawnScale + pan,
            y: (rect.minY - space.minY) / drawnScale,
            width: rect.width / drawnScale,
            height: rect.height / drawnScale
        )
    }

    /// The Space whose band across the screen holds `y`.
    func band(at y: CGFloat) -> Int? {
        slots.indices.first {
            let space = rect($0)
            return y >= space.minY - gap / 2 && y < space.maxY + gap / 2
        }
    }

    /// The Spaces drawn on the screen with the stack at rest at
    /// `offset`, nearest its middle first.
    func inView(at offset: Double) -> [Int] {
        let centre = middle(at: offset)
        return slots.indices
            .filter {
                let half = slots[$0].area.height * scale / 2
                return abs(middles[$0] - centre) < screen.height / 2 + half
            }
            .sorted {
                abs(middles[$0] - centre) < abs(middles[$1] - centre)
            }
    }
}
