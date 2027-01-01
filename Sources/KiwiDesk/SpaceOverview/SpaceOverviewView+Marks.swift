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
        let open = geometry.rect(space.region, in: index, pan: 0)
        var parts = [ShelfChipView.Part.text(space.id.raw)]
        if space.line.marker == .temporary {
            parts.append(.symbol("hourglass"))
        }
        let face = ShelfChipView.Face(parts, isCurrent: space.line.isShown)
        let area = column.areas[space.id].flatMap(DesktopsText.area)
            .map { ShelfChipView.Face([.text($0)], isBold: false) }
        // Nearer its own Space than the one above; at the screen's top
        // once that gap has scrolled off, below the menu bar.
        let top = column.spaces.map(\.bounds.minY).min() ?? 0
        let above = rect.minY - 7 - Self.nameHeight
        let pinned = top - column.frame.minY + 10
        // Over its Space it stands beside a bar at the side.
        let sides = pinned > above ? open : rect
        let room = sides.width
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
        // And below one at the top, once that has come down to it.
        let over = min(max((pinned - above) / (Self.nameHeight + 7), 0), 1)
        let below = max(0, open.minY + 10 - pinned)
        let y = min(
            max(above, pinned + below * over),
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
            // As a count: its plate is the Fill below it, a bar's too.
            let over = frame.intersection(rect)
            let isOnBar =
                !over.isEmpty
                && !open.insetBy(dx: -0.5, dy: -0.5).contains(over)
            chip.outline =
                isOnBar || fills.contains(where: frame.intersects)
                ? .init(surface.edge) : nil
            place(chip, face, frame, model.chrome.x * space.grow.x)
        }
        put(name, face, x: sides.minX, width)
        guard let area else { return }
        put(
            chip(space.id, in: &areaNames),
            area,
            x: sides.maxX - areaWidth,
            areaWidth
        )
    }

    func place(
        _ chip: ShelfChipView,
        _ face: ShelfChipView.Face,
        _ rect: CGRect,
        _ alpha: Double,
        look own: SpaceBarLook? = nil
    ) {
        chip.isHidden = !rect.intersects(bounds) || alpha <= 0
        chip.alphaValue = alpha
        guard !chip.isHidden else { return }
        chip.show(face, look: own ?? look)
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
            // A bar is never under a count.
            let open = geometry.rect(space.region, in: index, pan: 0)
            for mark in space.marks {
                guard let frame = space.drawn[mark.anchor] else { continue }
                let key = "\(space.id.raw)|\(mark.key)"
                keep.insert(key)
                let size = count(
                    mark.count,
                    key,
                    on: geometry.cut(frame, in: index, pan: space.pan.x),
                    in: (area, open),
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
                noteRest(rest, size, mark.end, space)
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
                    in: (area, open),
                    .top,
                    depth,
                    space,
                    isOnFill: isOnFill(shown)
                )
                let rest = shown.frame.map {
                    geometry.local($0, pan: space.pan.target)
                }
                noteRest(rest, size, .top, space)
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
        _ end: OverflowMark.End,
        _ space: SpaceOverviewSpace
    ) {
        guard let anchor else { return }
        let geometry = column.geometry
        countRests[space.id, default: []].append(
            Self.countFrame(
                end,
                size,
                on: anchor,
                in: (
                    geometry.local(space.area, pan: 0),
                    geometry.local(space.region, pan: 0)
                ),
                pan: space.pan.target * geometry.scale
            )
        )
    }

    /// Inside its Space, as the desk's mark is, and with its window
    /// where the row is scrolled, but never on a bar, which stands
    /// still: `open` is what the bars leave of `area`.
    private static func countFrame(
        _ end: OverflowMark.End,
        _ size: CGSize,
        on anchor: CGRect,
        in space: (area: CGRect, open: CGRect),
        pan: CGFloat
    ) -> CGRect {
        let (area, open) = space
        var frame = OverflowMark.frame(
            end: end,
            size: size,
            anchor: anchor,
            bounds: open.offsetBy(dx: -pan, dy: 0)
        )
        guard frame.intersects(area) else { return frame }
        if open.maxX < area.maxX {
            frame.origin.x = min(frame.minX, open.maxX - size.width)
        }
        if open.minX > area.minX {
            frame.origin.x = max(frame.minX, open.minX)
        }
        if open.maxY < area.maxY {
            frame.origin.y = min(frame.minY, open.maxY - size.height)
        }
        if open.minY > area.minY {
            frame.origin.y = max(frame.minY, open.minY)
        }
        return frame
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
        in room: (area: CGRect, open: CGRect),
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
            Self.countFrame(
                end,
                size,
                on: rect,
                in: room,
                pan: space.pan.x * column.geometry.drawnScale
            ),
            model.chrome.x * space.grow.x
        )
        return made(Self.depth(column.geometry.scale)).1
    }
}
