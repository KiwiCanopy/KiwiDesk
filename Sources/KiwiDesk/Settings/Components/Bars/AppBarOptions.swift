import KiwiDeskCore

/// Shared bar and shelf option value/label pairs (#291, #819,
/// #1517).
///
/// Every list is COMPUTED: a localized value stored for the life
/// of the process keeps the locale it was first read in (#1311).
enum AppBarOptions {
    /// The page's two-choice strips stand under their labels like its
    /// longer ones: some catalog's words outgrow the label column's
    /// row (`ChoiceStripFitTests`), and one page keeps one shape.
    static let stripsStack = true

    /// Every edge chooser's order, left to right across the
    /// screen with top before bottom (#2766) — not the enum's case
    /// order, which stays as stored.
    static let edgeOrder: [AppBarEdge] = [.left, .top, .bottom, .right]

    @MainActor
    static var edge: [(AppBarEdge, String)] {
        edgeOrder.map { ($0, edgeName($0)) }
    }

    /// An edge's name, as every edge row says it.
    @MainActor
    static func edgeName(_ edge: AppBarEdge) -> String {
        switch edge {
        case .top: return L("app_bar.edge.top", "Top")
        case .bottom: return L("app_bar.edge.bottom", "Bottom")
        case .left: return L("app_bar.edge.left", "Left")
        case .right: return L("app_bar.edge.right", "Right")
        }
    }

    @MainActor
    static var alignment: [(AppBarStyle.BarAlignment, String)] {
        AppBarStyle.BarAlignment.allCases.map {
            ($0, label($0))
        }
    }

    @MainActor
    private static func label(
        _ alignment: AppBarStyle.BarAlignment
    ) -> String {
        switch alignment {
        case .start:
            return L("app_bar.alignment.start", "Start")
        case .center:
            return L("app_bar.alignment.center", "Center")
        case .end:
            return L("app_bar.alignment.end", "End")
        }
    }

    /// Background plate drawing style (#390).
    @MainActor
    static var backgroundStyle: [(AppBarStyle.BackgroundStyle, String)] {
        [
            (.boxed, L("app_bar.background_style.boxed", "Boxed")),
            (.plain, L("app_bar.background_style.plain", "Plain")),
        ]
    }

    /// Background reach options.
    @MainActor
    static var backgroundFit: [(AppBarStyle.BackgroundFit, String)] {
        [
            (
                .hug,
                L(
                    "app_bar.background_fit.hug",
                    "Hug"
                )
            ),
            (
                .full,
                L(
                    "app_bar.background_fit.full",
                    "Full"
                )
            ),
        ]
    }

    @MainActor
    static var activeIndicator: [(AppBarStyle.ActiveIndicator, String)] {
        [
            (
                .outline,
                L("app_bar.active_indicator.outline", "Outline")
            ),
            (
                .edgeMark,
                L(
                    "app_bar.active_indicator.edge_mark",
                    "Edge mark"
                )
            ),
        ]
    }

    /// What a Space its screen does not show draws (#1683).
    @MainActor
    static var inactiveContent: [(SpaceBarStyle.InactiveContent, String)] {
        [
            (.apps, L("space_bar.inactive_content.apps", "Apps")),
            (
                .count,
                L("space_bar.inactive_content.count", "Window count")
            ),
        ]
    }

    /// Whether a bar's shelf stays shown or hides (#761).
    @MainActor
    static var visibility: [(ShelfVisibility, String)] {
        [
            (.always, L("bar.visibility.always", "Always")),
            (.auto, L("bar.visibility.auto", "Auto")),
            (.hidden, L("bar.visibility.hidden", "Hidden")),
        ]
    }

    /// The Pocket's own Show words (#2978): a catalog agrees them
    /// with Pocket, which its word for a bar may not share.
    @MainActor
    static var pocketVisibility: [(ShelfVisibility, String)] {
        [
            (.always, L("kiwishelf.show.pocket.always", "Always")),
            (.auto, L("kiwishelf.show.pocket.auto", "Auto")),
            (.hidden, L("kiwishelf.show.pocket.hidden", "Hidden")),
        ]
    }

    /// What names a Space item (#1535).
    @MainActor
    static var itemLabel: [(SpaceBarStyle.ItemLabel, String)] {
        [
            (
                .identifier,
                L("space_bar.item_label.identifier", "Name or icon")
            ),
            (.layout, L("space_bar.item_label.layout", "Layout")),
        ]
    }

    /// App icon rendering options (#294, #362).
    @MainActor
    static var iconSource: [(BarAppIconSource, String)] {
        [
            (
                .appImage,
                L("app_bar.icon_source.app_image", "App icons")
            ),
            (
                .appFont,
                L("app_bar.icon_source.app_font", "Symbols")
            ),
        ]
    }

    /// How a revealed bar comes onto its edge (#2497).
    @MainActor
    static var revealStyle: [(KiwiShelf.RevealStyle, String)] {
        [
            (.slide, L("kiwishelf.reveal_style.slide", "Slide")),
            (.grow, L("kiwishelf.reveal_style.grow", "Grow")),
            (.unfold, L("kiwishelf.reveal_style.unfold", "Unfold")),
            (.fade, L("kiwishelf.reveal_style.fade", "Fade")),
        ]
    }

    /// What the menu bar icon shows (#3532). "Name or icon" and
    /// "Layout" are the Space Bar's own label words; "KiwiDesk"
    /// is the product name.
    @MainActor
    static var menuBarIcon: [(KiwiShelf.MenuBarIcon, String)] {
        [
            (.auto, L("kiwishelf.menu_bar_icon.auto", "Auto")),
            (.logo, L("app.name", "KiwiDesk")),
            (
                .identifier,
                L("space_bar.item_label.identifier", "Name or icon")
            ),
            (.layout, L("space_bar.item_label.layout", "Layout")),
        ]
    }

    /// The shelf's bar order while both show (#1517).
    @MainActor
    static var order: [(KiwiShelf.Order, String)] {
        [
            (
                .spacesFirst,
                L("kiwishelf.order.spaces_first", "Spaces · Apps")
            ),
            (
                .appsFirst,
                L("kiwishelf.order.apps_first", "Apps · Spaces")
            ),
        ]
    }

    @MainActor
    static func orderTitle(_ order: KiwiShelf.Order) -> String {
        Self.order.first { $0.0 == order }?.1 ?? ""
    }

    /// Localized title for a given icon source option.
    @MainActor
    static func iconSourceTitle(_ source: BarAppIconSource) -> String {
        iconSource.first { $0.0 == source }?.1 ?? ""
    }
}
