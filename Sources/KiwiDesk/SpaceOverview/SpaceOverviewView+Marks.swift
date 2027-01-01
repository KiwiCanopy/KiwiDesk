import AppKit
import KiwiDeskCore

/// The names and the "+n" counts.
extension SpaceOverviewView {
    // MARK: the chips

    func drawChips(_ geometry: SpaceOverviewGeometry) {
        let shows = model.options.showsNames
        prune(&names, keep: shows ? Set(column.spaces.map(\.id)) : [])
        prune(&areaNames, keep: shows ? Set(column.areas.keys) : [])
        if shows {
            for (index, space) in column.spaces.enumerated() {
                let rect = geometry.rect(index)
                // No text is measured for a Space out of view.
                guard rect.insetBy(dx: 0, dy: -40).intersects(bounds) else {
                    names[space.id]?.isHidden = true
                    areaNames[space.id]?.isHidden = true
                    continue
                }
                drawNames(space, index, geometry)
            }
        }
        drawCounts(geometry)
    }

    private func prune<Key: Hashable>(
        _ chips: inout [Key: ShelfChipView],
        keep: Set<Key>
    ) {
        for (key, chip) in chips where !keep.contains(key) {
            chip.removeFromSuperview()
            chips[key] = nil
        }
    }

    private func chip<Key: Hashable>(
        _ key: Key,
        in chips: inout [Key: ShelfChipView]
    ) -> ShelfChipView {
        if let chip = chips[key] { return chip }
        let chip = ShelfChipView()
        chips[key] = chip
        self.chips.addSubview(chip)
        return chip
    }

    private static let nameHeight: CGFloat = 18

    private func drawNames(
        _ space: SpaceOverviewSpace,
        _ index: Int,
        _ geometry: SpaceOverviewGeometry
    ) {
        let rect = geometry.rect(index)
        var parts = [ShelfChipView.Part.text(space.id.raw)]
        if space.line.marker == .temporary {
            parts.append(.symbol("hourglass"))
        }
        let face = ShelfChipView.Face(parts, isCurrent: space.line.isShown)
        let area = column.areas[space.id].flatMap(DesktopsText.area)
            .map { ShelfChipView.Face([.text($0)], isBold: false) }
        let room = rect.width
        let name = chip(space.id, in: &names)
        let areaWidth =
            area.map {
                let chip = chip(space.id, in: &areaNames)
                return min(chip.width($0, in: look), room / 2)
            } ?? 0
        let width = min(
            name.width(face, in: look),
            room - (area == nil ? 0 : areaWidth + 8)
        )
        // Nearer its own Space than the one above; at the screen's top
        // once that gap has scrolled off, below the menu bar.
        let top = column.spaces.map(\.bounds.minY).min() ?? 0
        let y = min(
            max(
                rect.minY - 7 - Self.nameHeight,
                top - column.frame.minY + 10
            ),
            rect.maxY - Self.nameHeight - 10
        )
        let fills = space.windows.filter(isOnFill).compactMap {
            space.drawn[$0.id].map {
                geometry.cut($0, in: index, pan: space.pan.x)
            }
        }
        func put(
            _ chip: ShelfChipView,
            _ face: ShelfChipView.Face,
            x: CGFloat,
            _ width: CGFloat
        ) {
            let frame = CGRect(
                x: x,
                y: y,
                width: width,
                height: Self.nameHeight
            )
            // As a count: its plate is the Fill below it.
            chip.outline =
                fills.contains(where: frame.intersects)
                ? .init(surface.edge) : nil
            place(chip, face, frame, model.chrome.x * space.grow.x)
        }
        put(name, face, x: rect.minX, width)
        guard let area else { return }
        put(
            chip(space.id, in: &areaNames),
            area,
            x: rect.maxX - areaWidth,
            areaWidth
        )
    }

    func place(
        _ chip: ShelfChipView,
        _ face: ShelfChipView.Face,
        _ rect: CGRect,
        _ alpha: Double
    ) {
        chip.isHidden = !rect.intersects(bounds) || alpha <= 0
        chip.alphaValue = alpha
        guard !chip.isHidden else { return }
        chip.show(face, look: look)
        chip.frame = backingAlignedRect(rect, options: .alignAllEdgesNearest)
    }

    /// The "+n" at each end that hides windows, and Monocle's.
    private func drawCounts(_ geometry: SpaceOverviewGeometry) {
        var keep = Set<String>()
        countRests = [:]
        let depth = Self.depth(geometry.drawnScale)
        for (index, space) in column.spaces.enumerated()
        where geometry.rect(index).intersects(bounds) {
            let area = geometry.rect(index)
            let own = geometry.restSize(index)
            for mark in space.marks {
                guard let frame = space.drawn[mark.anchor] else { continue }
                let key = "\(space.id.raw)|\(mark.key)"
                keep.insert(key)
                let size = count(
                    mark.count,
                    key,
                    on: geometry.cut(frame, in: index, pan: space.pan.x),
                    in: area,
                    mark.end,
                    depth,
                    space,
                    isOnFill: isOnFill(space.window(mark.anchor))
                )
                let rest = space.window(mark.anchor)?.frame.map {
                    SpaceOverviewGeometry.cut(
                        geometry.local($0, pan: space.pan.target),
                        to: CGRect(origin: .zero, size: own)
                    )
                }
                noteRest(rest, size, in: own, mark.end, space)
            }
            let behind = space.stackedBehind
            if behind > 0,
                let shown = space.inside.last(where: { !$0.isFloating }),
                let frame = space.drawn[shown.id]
            {
                let key = "\(space.id.raw)|stack"
                keep.insert(key)
                let rect = geometry.rect(frame, in: index, pan: space.pan.x)
                let size = count(
                    behind,
                    key,
                    on: rect,
                    in: area,
                    .top,
                    depth,
                    space,
                    isOnFill: isOnFill(shown)
                )
                let rest = shown.frame.map {
                    geometry.local($0, pan: space.pan.target)
                }
                noteRest(rest, size, in: own, .top, space)
            }
        }
        prune(&counts, keep: keep)
    }

    /// How high a count is at `scale`.
    private static func depth(_ scale: CGFloat) -> CGFloat {
        max(14, 18 * scale)
    }

    /// Where a count goes once its window stands at `anchor`.
    private func noteRest(
        _ anchor: CGRect?,
        _ size: CGSize,
        in area: CGSize,
        _ end: OverflowMark.End,
        _ space: SpaceOverviewSpace
    ) {
        guard let anchor else { return }
        let slid = -space.pan.target * column.geometry.scale
        countRests[space.id, default: []].append(
            OverflowMark.frame(
                end: end,
                size: size,
                anchor: anchor,
                bounds: CGRect(origin: CGPoint(x: slid, y: 0), size: area)
            )
        )
    }

    /// Whether `window` is drawn on the Fill a chip wears too.
    private func isOnFill(_ window: SpaceOverviewSpace.Window?) -> Bool {
        art.mode == .panels || window?.isPlate == true
    }

    /// Draws a count; its size at rest.
    private func count(
        _ number: Int,
        _ key: String,
        on rect: CGRect,
        in area: CGRect,
        _ end: OverflowMark.End,
        _ depth: CGFloat,
        _ space: SpaceOverviewSpace,
        isOnFill: Bool
    ) -> CGSize {
        let chip = chip(key, in: &counts)
        func made(_ depth: CGFloat) -> (ShelfChipView.Face, CGSize) {
            let face = ShelfChipView.Face(
                [.text("+\(number)")],
                textSize: max(9, depth * 11 / 18),
                height: depth
            )
            let width = max(depth, chip.width(face, in: look))
            return (face, CGSize(width: width, height: depth))
        }
        chip.outline = isOnFill ? .init(surface.edge) : nil
        let (face, size) = made(depth)
        place(
            chip,
            face,
            // Inside its Space, as the desk's mark is, and with its
            // window where the row is scrolled.
            OverflowMark.frame(
                end: end,
                size: size,
                anchor: rect,
                bounds: area.offsetBy(
                    dx: -space.pan.x * column.geometry.drawnScale,
                    dy: 0
                )
            ),
            model.chrome.x * space.grow.x
        )
        return made(Self.depth(column.geometry.scale)).1
    }
}
