import SwiftUI

/// A favorite's mark on the Clipboard side (#4167): a kiwi slice.
/// The ghost, an empty circle, offers it. The two differ by shape,
/// so neither rests on colour.
struct KiwiSliceMark: View {
    let isFavorite: Bool
    /// The ghost's ink: the row's own secondary one.
    let ghost: AnyShapeStyle

    static let side: CGFloat = 16
    private static let rind: CGFloat = 1.5
    private static let seeds = 8
    private static let seed: CGFloat = 1.25

    var body: some View {
        if isFavorite {
            slice
        } else {
            Circle()
                .strokeBorder(ghost, lineWidth: 1.25)
                .frame(width: Self.side, height: Self.side)
        }
    }

    private var slice: some View {
        ZStack {
            Circle().fill(SettingsTheme.sliceFlesh)
            Circle()
                .strokeBorder(SettingsTheme.sliceRind, lineWidth: Self.rind)
            Ellipse()
                .fill(SettingsTheme.sliceCore)
                .frame(width: 5, height: 4)
            ForEach(0..<Self.seeds, id: \.self) { place in
                Circle()
                    .fill(SettingsTheme.sliceSeeds)
                    .frame(width: Self.seed, height: Self.seed)
                    .offset(Self.offset(of: place))
            }
        }
        .frame(width: Self.side, height: Self.side)
    }

    /// The seeds stand on an oval round the core.
    private static func offset(of place: Int) -> CGSize {
        let angle = (Double(place) + 0.5) / Double(seeds) * 2 * .pi
        return CGSize(width: cos(angle) * 4.4, height: sin(angle) * 4)
    }
}
