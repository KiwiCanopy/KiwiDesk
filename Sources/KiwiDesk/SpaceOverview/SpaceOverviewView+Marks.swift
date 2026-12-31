import AppKit
import KiwiDeskCore
import SwiftUI

/// The ring, the names, the "+n" counts and the line at the bottom.
extension SpaceOverviewView {
    /// A cell plate's colour, as on the desk: the shelf's Fill, solid.
    var plateFill: CGColor {
        KiwiShelf.hasColour(look.fillColor)
            ? NSColor(Color(kiwiHex: look.fillColor))
                .withAlphaComponent(1).cgColor
            : paint.ground
    }

    // MARK: the ring

    func drawRing(_ geometry: SpaceOverviewGeometry) {
        let round = ringed(geometry)
        for (layer, out) in [(ringGap, 2.5), (ring, 5.0)] {
            layer.isHidden = round == nil
            layer.opacity = Float(model.chrome.x)
            guard let round else { continue }
            layer.frame = round.rect.insetBy(dx: -out, dy: -out)
            layer.cornerRadius = round.radius + out
        }
        ring.borderColor = paint.ring
        ringGap.borderColor = paint.ringGap
        hover.borderColor = paint.hover
        hover.isHidden = true
        guard model.lift == nil, let id = model.hover,
            id != model.selection?.window,
            let place = model.place(of: id), place.column === column,
            let frame = column.spaces[place.index].drawn[id]
        else { return }
        hover.isHidden = false
        hover.opacity = Float(model.chrome.x)
        hover.frame = geometry.cut(
            frame,
            in: place.index,
            pan: column.spaces[place.index].pan.x
        ).insetBy(dx: -1.5, dy: -1.5)
        hover.cornerRadius = radius(geometry) + 1.5
    }

    /// The one ring: round the Space a drop goes into, else the
    /// selected window, else its empty Space.
    private func ringed(
        _ geometry: SpaceOverviewGeometry
    ) -> (rect: CGRect, radius: CGFloat)? {
        if let lift = model.lift {
            guard lift.refusal == nil, let target = lift.target,
                let index = column.index(of: target)
            else { return nil }
            return (
                geometry.rect(index),
                plateRadius(column.spaces[index], geometry)
            )
        }
        guard let selection = model.selection,
            selection.display == column.display,
            let index = column.index(of: selection.space)
        else { return nil }
        let space = column.spaces[index]
        guard let id = selection.window else {
            return model.query.isEmpty
                ? (geometry.rect(index), plateRadius(space, geometry)) : nil
        }
        return space.drawn[id].map {
            (
                id == space.flying
                    ? geometry.rect($0, in: index, pan: space.pan.x)
                    : geometry.cut($0, in: index, pan: space.pan.x),
                radius(geometry)
            )
        }
    }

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
                drawNames(space, over: rect)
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

    private func drawNames(_ space: SpaceOverviewSpace, over rect: CGRect) {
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
        let alpha = model.chrome.x * space.grow.x
        place(
            name,
            face,
            CGRect(x: rect.minX, y: y, width: width, height: Self.nameHeight),
            alpha
        )
        guard let area else { return }
        place(
            chip(space.id, in: &areaNames),
            area,
            CGRect(
                x: rect.maxX - areaWidth,
                y: y,
                width: areaWidth,
                height: Self.nameHeight
            ),
            alpha
        )
    }

    private func place(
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
        let scale = geometry.drawnScale
        let depth = max(14, 18 * scale)
        for (index, space) in column.spaces.enumerated()
        where geometry.rect(index).intersects(bounds) {
            let area = geometry.rect(index)
            for mark in space.marks {
                guard let frame = space.drawn[mark.anchor] else { continue }
                let key = "\(space.id.raw)|\(mark.key)"
                keep.insert(key)
                let rect = geometry.cut(frame, in: index, pan: space.pan.x)
                count(
                    mark.count,
                    key,
                    on: rect,
                    in: area,
                    mark.end,
                    depth,
                    space
                )
            }
            let behind = space.stackedBehind
            if behind > 0,
                let shown = space.inside.last(where: { !$0.isFloating }),
                let frame = space.drawn[shown.id]
            {
                let key = "\(space.id.raw)|stack"
                keep.insert(key)
                let rect = geometry.rect(frame, in: index, pan: space.pan.x)
                count(behind, key, on: rect, in: area, .top, depth, space)
            }
        }
        prune(&counts, keep: keep)
    }

    private func count(
        _ number: Int,
        _ key: String,
        on rect: CGRect,
        in area: CGRect,
        _ end: OverflowMark.End,
        _ depth: CGFloat,
        _ space: SpaceOverviewSpace
    ) {
        let face = ShelfChipView.Face(
            [.text("+\(number)")],
            textSize: max(9, depth * 11 / 18),
            height: depth
        )
        let chip = chip(key, in: &counts)
        let wide = max(depth, chip.width(face, in: look))
        place(
            chip,
            face,
            // Inside its Space, as the desk's mark is, and with its
            // window where the row is scrolled.
            OverflowMark.frame(
                end: end,
                size: CGSize(width: wide, height: depth),
                anchor: rect,
                bounds: area.offsetBy(
                    dx: -space.pan.x * column.geometry.drawnScale,
                    dy: 0
                )
            ),
            model.chrome.x * space.grow.x
        )
    }

    // MARK: the line

    func drawLine() {
        let face = ShelfChipView.Face(
            SpaceOverviewLine.parts(model),
            isBold: false,
            height: 22
        )
        let hides =
            !showsLine || face.parts.isEmpty
        let width = min(
            line.width(face, in: look),
            bounds.width - 40
        )
        place(
            line,
            face,
            CGRect(
                x: (bounds.width - width) / 2,
                y: bounds.height - 16 - 22,
                width: width,
                height: 22
            ),
            hides ? 0 : model.chrome.x
        )
    }
}
