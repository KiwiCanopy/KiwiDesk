import CoreGraphics
import KiwiDeskCore

extension SpaceOverviewSpace {
    /// One window of it. Frames are the desk's points, from the top
    /// left of the Space's area.
    struct Window: Equatable, Identifiable {
        enum Place: Equatable {
            case shown(CGRect)
            case plate(CGRect)
            /// Left out by the layout, behind a "+n".
            case behind
            /// In macOS full screen: last in the Space's row.
            case fullScreen(CGRect)
        }

        let info: DesktopOverview.Window
        let place: Place
        let isFloating: Bool
        /// Its real size, which its place need not have (`SpaceDesk`).
        let size: CGSize
        /// Which of its edges is before it and which after.
        var flow: DropFlow?
        var id: WindowID { info.id }

        /// Where the picture draws it, nil where it does not.
        var frame: CGRect? {
            switch place {
            case .shown(let frame), .plate(let frame),
                .fullScreen(let frame):
                frame
            case .behind: nil
            }
        }

        var isPlate: Bool {
            if case .plate = place { true } else { false }
        }

        func moved(_ x: CGFloat, _ y: CGFloat) -> Window {
            let to: Place =
                switch place {
                case .shown(let rect): .shown(rect.offsetBy(dx: x, dy: y))
                case .plate(let rect): .plate(rect.offsetBy(dx: x, dy: y))
                case .behind, .fullScreen: place
                }
            return isFloating
                ? self
                : Window(
                    info: info,
                    place: to,
                    isFloating: false,
                    size: size,
                    flow: flow
                )
        }
    }
}
