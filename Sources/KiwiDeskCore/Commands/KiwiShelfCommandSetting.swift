import CoreGraphics
import Foundation

/// Parsed `kiwishelf.set_*` setting (#1517). Speaks the bars' one
/// vocabulary and error type (`AppBarSettingError`), so a shared
/// field's message reads the same as a per-bar one.
enum KiwiShelfCommandSetting {
    case alignment(KiwiShelf.Alignment)
    case order(KiwiShelf.Order)
    case minimum(CGFloat)
    case thickness(CGFloat)
    case outerMargin(CGFloat)
    case innerMargin(CGFloat)
    case backgroundStyle(KiwiShelf.BackgroundStyle)
    case liquidGlass(Bool)
    case backgroundFit(KiwiShelf.BackgroundFit)
    case cornerRoundness(CGFloat)
    case border(Bool)
    case borderWidth(CGFloat)
    case highlightWidth(CGFloat)
    case handleThickness(CGFloat)
    case itemGap(CGFloat)
    case glyphSize(CGFloat)
    case fontSize(CGFloat)
    case fontFamily(String)
    case fontWeight(Int)
    case iconSource(BarAppIconSource)
    case dimFactor(CGFloat)
    case revealTimeout(Double)
    case revealStyle(KiwiShelf.RevealStyle)
    case pocketEdge(AppBarEdge)
    /// `set_pocket_edge(edge, screen)` — one screen's pocket edge
    /// (#3376), the screen already resolved to its fingerprint;
    /// `KiwiCore` applies it through `ScreenEdged.setEdge(_:on:
    /// among:)` with `liveScreenEdgeScope`.
    case pocketScreenEdge(AppBarEdge, screen: String)
    case pocketPosition(CGFloat)
    case pocketVisibility(ShelfVisibility)
    case maximizedVisibility(KiwiShelf.MaximizedVisibility)
    case pocketDragReveal(Bool)
    case menuBarIcon(KiwiShelf.MenuBarIcon)
    case fillFade(CGFloat)
    case tintHubAndPlates(Bool)
    case readingContrast(Double)
    case color(WritableKeyPath<KiwiShelf, String>, String)

    /// Parses a setter's field (the verb minus `set_`) and args.
    static func parse(
        field: String,
        args: [JSONValue]
    ) -> Result<KiwiShelfCommandSetting, AppBarSettingError> {
        if let setting = parseChoice(field: field, args: args) {
            return setting
        }
        if let keyword = numberFields[field] {
            guard let value = args.first?.numberValue,
                value.isFinite
            else { return .failure("expected a length (pt)") }
            return .success(keyword(max(lengthFloor, value)))
        }
        if let path = colorFields[field] {
            // The palette register says which colour takes ""
            // (`ColorPaletteKeys.adaptive`, #3357).
            let automatic = ColorPaletteKeys.allowsAutomatic(
                "kiwishelf.\(field)"
            )
            return BarColorArg.parse(args, automatic: automatic)
                .map { .color(path, $0) }
        }
        return .failure("unknown kiwishelf setting: \(field)")
    }

    private static func parseChoice(
        field: String,
        args: [JSONValue]
    ) -> Result<KiwiShelfCommandSetting, AppBarSettingError>? {
        switch field {
        case "alignment":
            return BarSettingChoice.value(
                args,
                KiwiShelf.Alignment.self
            ).map(Self.alignment)
        case "order":
            return BarSettingChoice.value(args, KiwiShelf.Order.self)
                .map(Self.order)
        case "reveal_style":
            return BarSettingChoice.value(
                args,
                KiwiShelf.RevealStyle.self
            ).map(Self.revealStyle)
        case "minimum":
            guard let value = args.first?.numberValue,
                value.isFinite
            else { return .failure("expected a percentage") }
            return .success(.minimum(value))
        case "pocket_edge":
            return BarSettingChoice.edge(args).map { parsed in
                parsed.screen.map {
                    .pocketScreenEdge(parsed.edge, screen: $0)
                } ?? .pocketEdge(parsed.edge)
            }
        case "pocket_visibility":
            return BarSettingChoice.value(args, ShelfVisibility.self)
                .map(Self.pocketVisibility)
        case "maximized_visibility":
            return BarSettingChoice.value(
                args,
                KiwiShelf.MaximizedVisibility.self
            ).map(Self.maximizedVisibility)
        case "menu_bar_icon":
            return BarSettingChoice.value(
                args,
                KiwiShelf.MenuBarIcon.self
            ).map(Self.menuBarIcon)
        case "pocket_position":
            guard let value = args.first?.numberValue,
                value.isFinite
            else { return .failure("expected a percentage (0–100)") }
            return .success(.pocketPosition(value))
        case "icon_source":
            return BarSettingChoice.value(
                args,
                BarAppIconSource.self
            ).map(Self.iconSource)
        case "dim_factor":
            guard let value = args.first?.numberValue,
                value.isFinite
            else { return .failure("expected an opacity (0.05–1)") }
            return .success(.dimFactor(value))
        case "background_style":
            return BarSettingChoice.value(
                args,
                KiwiShelf.BackgroundStyle.self
            ).map(Self.backgroundStyle)
        case "background_fit":
            return BarSettingChoice.value(
                args,
                KiwiShelf.BackgroundFit.self
            ).map(Self.backgroundFit)
        case "font_family":
            guard let name = args.first?.stringValue,
                !name.trimmingCharacters(in: .whitespaces).isEmpty
            else { return .failure("expected a font family name") }
            return .success(.fontFamily(name))
        case "font_weight":
            return fontWeight(args.first)
        case "liquid_glass":
            guard let flag = args.first?.boolValue else {
                return .failure("expected boolean")
            }
            return .success(.liquidGlass(flag))
        case "border":
            guard let flag = args.first?.boolValue else {
                return .failure("expected boolean")
            }
            return .success(.border(flag))
        case "pocket_drag_reveal":
            guard let flag = args.first?.boolValue else {
                return .failure("expected boolean")
            }
            return .success(.pocketDragReveal(flag))
        case "tint_hub_and_plates":
            guard let flag = args.first?.boolValue else {
                return .failure("expected boolean")
            }
            return .success(.tintHubAndPlates(flag))
        case "fill_fade":
            guard let value = args.first?.numberValue,
                value.isFinite
            else { return .failure("expected a percentage") }
            return .success(.fillFade(value))
        case "reading_contrast":
            guard let value = args.first?.numberValue,
                value.isFinite
            else { return .failure("expected a contrast ratio (1–4.5)") }
            return .success(.readingContrast(value))
        case "reveal_timeout":
            guard let value = args.first?.numberValue,
                value.isFinite
            else { return .failure("expected seconds") }
            return .success(.revealTimeout(value))
        default:
            return nil
        }
    }

    /// A weight as a number (100–900) or a name (#1681).
    private static func fontWeight(
        _ arg: JSONValue?
    ) -> Result<KiwiShelfCommandSetting, AppBarSettingError> {
        if let value = arg?.numberValue, value.isFinite {
            return .success(.fontWeight(KiwiShelf.clampFontWeight(value)))
        }
        if let name = arg?.stringValue.flatMap(BarFontWeight.named) {
            return .success(.fontWeight(name.value))
        }
        let names = BarFontWeight.expectedList
        let low = KiwiShelf.fontWeightRange.lowerBound
        let high = KiwiShelf.fontWeightRange.upperBound
        return .failure("expected a weight (\(low)–\(high)) or \(names)")
    }

    /// The floor every length field takes before its own clamp.
    static let lengthFloor: CGFloat = 0

    private static var numberFields:
        [String: (CGFloat) -> KiwiShelfCommandSetting]
    {
        [
            "thickness": Self.thickness,
            "outer_margin": Self.outerMargin,
            "inner_margin": Self.innerMargin,
            "corner_roundness": Self.cornerRoundness,
            "border_width": Self.borderWidth,
            "highlight_width": Self.highlightWidth,
            "handle_thickness": Self.handleThickness,
            "item_gap": Self.itemGap,
            "glyph_size": Self.glyphSize,
            "font_size": Self.fontSize,
        ]
    }

    /// Colour fields by wire key. Internal, not private: a palette
    /// (#375) routes through these same validated setters.
    static var colorFields: [String: WritableKeyPath<KiwiShelf, String>] {
        [
            "item_color": \.itemColor,
            "active_item_color": \.activeItemColor,
            "highlight_color": \.highlightColor,
            "hover_fill_color": \.hoverFillColor,
            "hover_item_color": \.hoverItemColor,
            "fill_color": \.fillColor,
            "border_color": \.borderColor,
            "group_badge_color": \.groupBadgeColor,
            "group_badge_text_color": \.groupBadgeTextColor,
            "handle_color": \.handleColor,
        ]
    }

    /// Writes the value into the shelf, clamped where the shelf
    /// has a floor or a range.
    func apply(to shelf: inout KiwiShelf) {
        switch self {
        case .alignment(let value): shelf.alignment = value
        case .order(let value): shelf.order = value
        case .revealStyle(let value): shelf.revealStyle = value
        case .pocketEdge(let value): shelf.pocketEdges.setEdge(value)
        case .pocketScreenEdge: break
        case .pocketVisibility(let value): shelf.pocketVisibility = value
        case .maximizedVisibility(let value):
            shelf.maximizedVisibility = value
        case .pocketDragReveal(let value): shelf.pocketDragReveal = value
        case .menuBarIcon(let value): shelf.menuBarIcon = value
        case .pocketPosition(let value):
            shelf.pocketPosition = KiwiShelf.clampPocketPosition(value)
        case .minimum(let value):
            shelf.minimum = min(
                max(value, KiwiShelf.minimumRange.lowerBound),
                KiwiShelf.minimumRange.upperBound
            )
        case .thickness(let value):
            shelf.thickness = max(KiwiShelf.minThickness, value)
        case .outerMargin(let value):
            shelf.outerMargin = max(KiwiShelf.minMargin, value)
        case .innerMargin(let value):
            shelf.innerMargin = max(KiwiShelf.minMargin, value)
        case .backgroundStyle(let value): shelf.backgroundStyle = value
        case .liquidGlass(let value): shelf.liquidGlass = value
        case .backgroundFit(let value): shelf.backgroundFit = value
        case .cornerRoundness(let value): shelf.cornerRoundness = value
        case .border(let value): shelf.border = value
        case .borderWidth(let value):
            shelf.borderWidth = KiwiShelf.clampBorderWidth(value)
        case .highlightWidth(let value):
            shelf.highlightWidth = KiwiShelf.clampHighlightWidth(value)
        case .handleThickness(let value):
            shelf.handleThickness = KiwiShelf.clampHandleThickness(value)
        case .itemGap(let value):
            shelf.itemGap = max(KiwiShelf.minItemGap, value)
        case .glyphSize(let value):
            shelf.glyphSize = max(0, value)
        case .fontSize(let value): shelf.fontSize = value
        case .fontFamily(let value): shelf.fontFamily = value
        case .fontWeight(let value): shelf.fontWeight = value
        case .iconSource(let value): shelf.iconSource = value
        case .dimFactor(let value):
            shelf.dimFactor = AppBarStyle.clampDim(value)
        case .revealTimeout(let value):
            shelf.revealTimeout = KiwiShelf.clampRevealTimeout(value)
        case .tintHubAndPlates(let value): shelf.tintHubAndPlates = value
        case .fillFade(let value):
            shelf.fillFade = KiwiShelf.clampFillFade(value)
        case .readingContrast(let value):
            shelf.readingContrast = KiwiShelf.clampReadingContrast(value)
        case .color(let path, let hex): shelf[keyPath: path] = hex
        }
    }
}
