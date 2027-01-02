/// Gaps (`GapSetting`, outer/inner + per-space override).

enum GapsKey: String, CaseIterable, Hashable {
    case outerTop = "settings.gapsGlobal.outer.top"
    case outerBottom = "settings.gapsGlobal.outer.bottom"
    case outerLeft = "settings.gapsGlobal.outer.left"
    case outerRight = "settings.gapsGlobal.outer.right"
    case innerHorizontal = "settings.gapsGlobal.inner.horizontal"
    case innerVertical = "settings.gapsGlobal.inner.vertical"
    case outerBorder = "settings.gapsGlobal.border.outer"
    case innerBorder = "settings.gapsGlobal.border.inner"
    case outer = "settings.gapsGlobal.outer (master)"
    case inner = "settings.gapsGlobal.inner (master)"
    case perSpaceOverride = "settings.gapsOverride[space]"
}

extension GapsKey {
    var placement: SettingPlacement {
        switch self {
        case .outerTop, .outerBottom, .outerLeft, .outerRight,
            .innerHorizontal, .innerVertical:
            return .row(.gapsAndBorders, .gaps, .showMore)
        case .outer, .inner:
            // Live while the edges differ (#1383): the readout
            // says "mixed" and the `?` acknowledges, never a grey.
            return .row(.gapsAndBorders, .gaps, .atRest)
        case .outerBorder, .innerBorder:
            // Waits on the border while unchecked (#4608).
            return .row(
                .gapsAndBorders,
                .gaps,
                .atRest,
                gate: .setting(.borders(.borderEnabled))
            )
        case .perSpaceOverride:
            // A Space's own gaps (#1775), first in its overrides,
            // inert while the Space floats or Monocle maximizes
            // (#3123).
            return .row(
                .spacesAndLayouts,
                .perSpaceOverrides,
                .atRest,
                gate: .anyOf([
                    .spaces(.spaceModes),
                    .layout(.monocleMaximizeWindows),
                ])
            )
        }
    }
}

extension GapsKey {
    var text: SettingRowText {
        switch self {
        case .outerTop:
            return .text("gaps.top")
        case .outerBottom:
            return .text("gaps.bottom")
        case .outerLeft:
            return .text("gaps.left")
        case .outerRight:
            return .text("gaps.right")
        case .innerHorizontal:
            return .text("gaps.horizontal")
        case .innerVertical:
            return .text("gaps.vertical")
        case .outerBorder:
            return .text("gaps.outer.border")
        case .innerBorder:
            return .text("gaps.inner.border")
        case .outer:
            return .text("gaps.outer")
        case .inner:
            return .text("gaps.inner")
        case .perSpaceOverride:
            return .text("gaps.title")
        }
    }
}
