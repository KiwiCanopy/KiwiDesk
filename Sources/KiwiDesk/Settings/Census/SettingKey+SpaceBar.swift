/// The Space Bar (`SpaceBarStyle`) slice of the census.

enum SpaceBarKey: String, CaseIterable, Hashable {
    case spaceBarReserve = "settings.spaceBarStyle.reserve"
    case spaceBarVisibility = "settings.spaceBarStyle.visibility"
    case spaceBarActiveIndicator = "settings.spaceBarStyle.activeIndicator"
    case spaceBarHideEmpty = "settings.spaceBarStyle.hideEmpty"
    case spaceBarGroupAdjacent =
        "settings.spaceBarStyle.groupAdjacentWindows"
    case spaceBarShowFrontApp = "settings.spaceBarStyle.showFrontApp"
    case spaceBarShowLineup = "settings.spaceBarStyle.showLineup"
    case spaceBarSpringDelay = "settings.spaceBarStyle.springDelay"
    case spaceBarInactiveContent =
        "settings.spaceBarStyle.inactiveContent"
    case spaceBarItemLabel = "settings.spaceBarStyle.itemLabel"
    case spaceBarGlyphSpan = "settings.spaceBarStyle.glyphSpan"
    case spaceBarGlyphGap = "settings.spaceBarStyle.glyphGap"
    case spaceBarFrontAppTitleCap =
        "settings.spaceBarStyle.frontAppTitleCap"
    case spaceBarActiveDimFactor = "settings.spaceBarStyle.activeDimFactor"
    case spaceBarStickyBadge = "settings.spaceBarStyle.stickyBadge"
    case spaceBarFocusedItemColor = "settings.spaceBarStyle.focusedItemColor"
    case spaceBarFocusedHighlightColor =
        "settings.spaceBarStyle.focusedHighlightColor"
}

extension SpaceBarKey {
    var placement: SettingPlacement {
        switch self {
        case .spaceBarVisibility:
            // Behind the Show master's Each bar drawer (#761); a
            // hidden bar's shortcut still shows it, so it gates
            // nothing.
            return .row(.bars, .kiwishelf, .showMore)
        case .spaceBarHideEmpty, .spaceBarShowFrontApp,
            .spaceBarGroupAdjacent, .spaceBarActiveIndicator,
            .spaceBarInactiveContent, .spaceBarItemLabel:
            return .row(.bars, .spaceBar, .atRest)
        case .spaceBarShowLineup:
            // Inert until a lineup exists (#4230).
            return .row(
                .bars,
                .spaceBar,
                .atRest,
                gate: .setting(.spaces(.lineups))
            )
        case .spaceBarSpringDelay, .spaceBarGlyphSpan,
            .spaceBarGlyphGap:
            // The Fine-tuning drawer: numbers (#2507).
            return .row(.bars, .spaceBar, .showMore)
        case .spaceBarFrontAppTitleCap:
            // Leads Fine-tuning, under its gate; inert while the
            // front segment is off.
            return .row(
                .bars,
                .spaceBar,
                .showMore,
                gate: .setting(.spaceBar(.spaceBarShowFrontApp))
            )
        case .spaceBarActiveDimFactor, .spaceBarStickyBadge:
            return .luaOnly
        case .spaceBarReserve:
            // Lua/CLI only by ruling (#1524): its dead zone
            // is a cost a row would have to explain.
            return .luaOnly
        case .spaceBarFocusedItemColor:
            // Inert when front-app is off or icon source does not tint.
            return .row(
                .coloursAndMotion,
                .secondAccent,
                .showMore,
                gate: .anyOf([
                    .kiwishelf(.iconSource),
                    .spaceBar(.spaceBarShowFrontApp),
                    .kiwishelf(.spaceBarEdge),
                ])
            )
        case .spaceBarFocusedHighlightColor:
            // Inert while no front-app segment draws (#1856).
            return .row(
                .coloursAndMotion,
                .secondAccent,
                .showMore,
                gate: .setting(.spaceBar(.spaceBarShowFrontApp))
            )
        }
    }
}

extension SpaceBarKey {
    var text: SettingRowText {
        switch self {
        case .spaceBarVisibility:
            return .text("kiwishelf.show.space_bar")
        case .spaceBarActiveIndicator:
            return .text("space_bar.active_indicator.label")
        case .spaceBarHideEmpty:
            return .text(
                "space_bar.hide_empty",
                help: "space_bar.hide_empty.help"
            )
        case .spaceBarGroupAdjacent:
            return .text(
                "space_bar.group_adjacent",
                help: "space_bar.group_adjacent.help"
            )
        case .spaceBarShowFrontApp:
            return .text(
                "space_bar.show_front_app",
                help: "space_bar.show_front_app.help"
            )
        case .spaceBarShowLineup:
            return .text(
                "space_bar.show_lineup",
                help: "space_bar.show_lineup.help"
            )
        case .spaceBarSpringDelay:
            return .text(
                "space_bar.spring_delay",
                help: "space_bar.spring_delay.help"
            )
        case .spaceBarInactiveContent:
            return .text(
                "space_bar.inactive_content",
                help: "space_bar.inactive_content.help"
            )
        case .spaceBarItemLabel:
            return .text(
                "space_bar.item_label",
                help: "space_bar.item_label.help"
            )
        case .spaceBarGlyphSpan:
            return .text(
                "space_bar.glyph_span",
                help: "space_bar.glyph_span.help"
            )
        case .spaceBarGlyphGap:
            return .text(
                "space_bar.glyph_gap",
                help: "space_bar.glyph_gap.help"
            )
        case .spaceBarFrontAppTitleCap:
            return .text(
                "space_bar.front_app_title_cap",
                help: "space_bar.front_app_title_cap.help"
            )
        case .spaceBarActiveDimFactor, .spaceBarStickyBadge,
            .spaceBarReserve:
            return .none
        case .spaceBarFocusedItemColor:
            return .text(
                "space_bar.color.focused_item",
                help: "space_bar.color.focused_item.help"
            )
        case .spaceBarFocusedHighlightColor:
            return .text(
                "space_bar.color.focused_highlight",
                help: "space_bar.color.focused_highlight.help"
            )
        }
    }
}
