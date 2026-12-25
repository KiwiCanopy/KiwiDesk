import CoreGraphics
import KiwiDeskCore

/// Where the Screen or area picker's choice is (#4152 ▸ lane 6): the
/// connected screens in place, each cut into its stored areas, with
/// the picked ones marked. Pure; `BarsScopePicture` draws it.
enum BarsScopeLocator {
    struct Pane: Equatable, Identifiable {
        let id: String
        let rect: CGRect
        let picked: Bool
    }

    struct Layout: Equatable {
        var panes: [Pane] = []
        /// Screens whose picked area no pane draws: a value left
        /// behind by a split that has changed since.
        var outlined: [CGRect] = []
        var size: CGSize = .zero
    }

    /// The room between two panes of one screen, and round each
    /// screen, so two that touch stand twice as far apart.
    static let gap: CGFloat = 2

    /// Empty while `scopes` holds nothing to tell apart. `picked` nil
    /// is All screens. Twins share a number's pick, since a screen is
    /// told by its fingerprint.
    static func layout(
        displays: [Display],
        mainID: DisplayID?,
        order: ScreenOrder,
        shares: [String: ScreenShares],
        scopes: [String],
        picked: String?,
        canvas: CGSize
    ) -> Layout {
        guard scopes.count > 1 else { return Layout() }
        // As stored: a split too small to draw still has areas here.
        let splits = shares.splits(order: order, floors: .unfloored)
        let drawn = ScreenArrangement.layout(
            displays: displays,
            mainID: mainID,
            canvas: canvas,
            hostsChips: false,
            splits: splits
        )
        let slot = picked.flatMap(ScreenSlotKey.init(parsing:))
        var result = Layout(size: drawn.contentSize)
        for screen in drawn.displays {
            let fingerprint = screen.display.fingerprint
            let holdsPick =
                slot.map {
                    order.holds($0)
                        && order.numbers(of: fingerprint).contains($0.number)
                } ?? false
            let face = screen.rect.insetBy(dx: gap, dy: gap)
            let areas = ScreenArrangement.unitAreas(of: splits[fingerprint])
            for area in areas {
                result.panes.append(
                    Pane(
                        id: "\(screen.id)#\(area.id)",
                        rect: pane(area.rect, on: face),
                        picked: picked == nil
                            || holdsPick && slot?.areaID == area.id
                    )
                )
            }
            if holdsPick, !areas.contains(where: { $0.id == slot?.areaID }) {
                result.outlined.append(face)
            }
        }
        return result
    }

    /// A unit area on its screen, `gap` apart from its neighbours and
    /// flush with the screen's own edges.
    private static func pane(_ unit: CGRect, on screen: CGRect) -> CGRect {
        let rect = ScreenArrangement.paneRect(unit, in: screen.size)
        let minX = rect.minX > 0 ? rect.minX + gap / 2 : 0
        let minY = rect.minY > 0 ? rect.minY + gap / 2 : 0
        let maxX =
            unit.maxX < 0.999 ? rect.maxX - gap / 2 : screen.width
        let maxY =
            unit.maxY < 0.999 ? rect.maxY - gap / 2 : screen.height
        return CGRect(
            x: screen.minX + minX,
            y: screen.minY + minY,
            width: max(0, maxX - minX),
            height: max(0, maxY - minY)
        )
    }
}
