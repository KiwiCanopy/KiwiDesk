import CoreGraphics

/// The current lineup as the Space Bar's one lineup cell shows it
/// (#4230): beside the Spaces and never among them, since `items`
/// scroll and their first may be the layer.
public struct SpaceBarLineup: Equatable, Sendable {
    /// The lineup that shows, or nil while none does.
    let name: String?
    let glyph: SpaceGlyph
    /// Whether `new_lineup` made it (#4234).
    var temporary = false
    /// Whether the cell closes the run instead of opening it.
    private(set) var atEnd = false

    /// No lineup showing.
    static let none = SpaceBarLineup(
        name: nil,
        glyph: .symbol("rectangle.split.2x2")
    )

    init(name: String?, glyph: SpaceGlyph, temporary: Bool = false) {
        self.name = name
        self.glyph = glyph
        self.temporary = temporary
    }

    /// On the run's outer end: the App Bar's side where it shares
    /// the edge is the one the cell keeps clear of. The plan and
    /// the draw both ask here, so the length they reserve agrees.
    func placed(besideAppBar: Bool, shelf: KiwiShelf) -> Self {
        var placed = self
        placed.atEnd = besideAppBar && shelf.order == .appsFirst
        return placed
    }

    /// The cell's length on a shelf `depth` deep, whatever it shows
    /// and whichever way the bar runs.
    static func cellLength(depth: CGFloat) -> CGFloat {
        (depth * 1.1).rounded()
    }

    /// What the cell adds to the run: itself, its rule and the gap
    /// on each side of the rule.
    static func extent(
        _ lineup: Self?,
        depth: CGFloat,
        gap: CGFloat
    ) -> CGFloat {
        lineup == nil
            ? 0
            : cellLength(depth: depth) + 2 * gap
                + BarDivider.sectionThickness
    }
}
