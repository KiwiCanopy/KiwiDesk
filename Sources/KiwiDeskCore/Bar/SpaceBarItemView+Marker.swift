import AppKit

/// The Space marker, drawn inline after the identifier in the
/// identifier's own ink — a separate view, so the identifier's ink
/// framing (#1529/#1543) is untouched — and the Space's announced
/// sentence: a held Space (#1507) wears two screens, naming where
/// it was held from, and a temporary one (#1790) an hourglass. A
/// Space is never both, so they share the slot. Never gated on
/// `style.stickyBadge`: it is no window-state badge, and the marker
/// and the sentence are the whole affordance either has.
extension SpaceBarItemView {
    /// Which marker a Space wears — one value, so a Space cannot
    /// carry two.
    enum Marker: Equatable {
        case held(Held)
        case temporary
        /// Tiling off (#3008) wins the slot; `beside` is the held
        /// or temporary state it covers, which the sentence names.
        case tilingOff(beside: SpaceState?)

        init(_ state: SpaceState) {
            switch state {
            case .held(let held): self = .held(held)
            case .temporary: self = .temporary
            }
        }

        /// The SF Symbol it draws: outlines, so each reads as an
        /// object rather than a mark to decode.
        var symbol: String {
            switch self {
            case .held: return ConceptSymbol.screens
            case .temporary: return "hourglass"
            case .tilingOff: return StatusSpaceMark.tilingOffSymbol
            }
        }

        /// The held or temporary state, under tiling off or not.
        var spaceState: SpaceState? {
            switch self {
            case .held(let held): return .held(held)
            case .temporary: return .temporary
            case .tilingOff(let beside): return beside
            }
        }
    }

    /// A Space's held or temporary state — never both (#1790).
    enum SpaceState: Equatable {
        case held(Held)
        case temporary
    }

    /// Where this item's Space was held from, if it is held.
    var held: Held? {
        if case .held(let held)? = marker?.spaceState { return held }
        return nil
    }

    /// What the bar says about a held Space: the screen it came
    /// from, and its name there when it was renumbered.
    struct Held: Equatable {
        let screenName: String
        let originName: SpaceID?
        /// The profile it was held from; nil for a Standard.
        var profileName: String? = nil
    }

    /// The symbol the marker draws now, if any.
    var markerSymbol: String? {
        markerView.isHidden ? nil : marker?.symbol
    }

    /// The marker's side along the bar: a little taller than the
    /// identifier's digits, so a thin glyph still reads.
    static func markerSide(cell: CGFloat) -> CGFloat {
        (cell * 0.55).rounded()
    }

    /// How far the marker tucks back into the identifier cell: the
    /// slack beside a text identifier's centred ink (negative where
    /// the ink reaches past the cell), so it sits beside the digits
    /// (owner eyeball 2026-09-30); a symbol takes a fixed share, and
    /// a collapsed item none, its count disc owning the corner.
    static func markerTuck(
        cell: CGFloat,
        ink: CGFloat?,
        collapsed: Bool = false
    ) -> CGFloat {
        guard !collapsed else { return 0 }
        return ink.map { ((cell - $0) / 2).rounded(.down) }
            ?? (cell * 0.15).rounded()
    }

    /// How much a marker adds to the item's length — its side and
    /// the gap before it, less the tuck; zero without one. `ink` is
    /// the text identifier's ink width, nil for a symbol.
    static func markerLength(
        cell: CGFloat,
        marked: Bool,
        ink: CGFloat? = nil,
        collapsed: Bool = false
    ) -> CGFloat {
        guard marked else { return 0 }
        return markerSide(cell: cell) + 2
            - markerTuck(cell: cell, ink: ink, collapsed: collapsed)
    }

    /// A text identifier's ink width in `font`; nil for a symbol.
    static func identifierInk(_ glyph: SpaceGlyph, font: NSFont) -> CGFloat? {
        guard case .text(let text, _) = glyph else { return nil }
        return BarTextGlyph.metrics(text, font: font).ink.width
    }

    /// The drawn identifier's ink width, as the length measured it.
    var identifierInkWidth: CGFloat? {
        guard case .text = spaceGlyph else { return nil }
        return BarTextGlyph.metrics(of: identifierLabel).ink.width
    }

    /// Monochrome at regular weight, in the identifier's own ink,
    /// dimming and lighting with it.
    func styleMarker() {
        markerView.isHidden = marker == nil
        guard let marker else { return }
        markerView.image = NSImage(
            systemSymbolName: marker.symbol,
            accessibilityDescription: nil
        )?.withSymbolConfiguration(
            NSImage.SymbolConfiguration(pointSize: 0, weight: .regular)
                .applying(.preferringMonochrome())
        )
        switch spaceGlyph {
        case .symbol:
            markerView.contentTintColor = stateColor
            markerView.alphaValue = 1
        case .text(_, let tinted):
            markerView.contentTintColor = tinted ? stateColor : .labelColor
            markerView.alphaValue = tinted ? 1 : untintedAlpha
        }
    }

    /// Places the marker after the identifier cell ending at
    /// `offset`, centred across the item on its alignment rect so
    /// a glyph's uneven padding does not pull it off centre.
    func layoutMarker(after offset: CGFloat, cell: CGFloat) {
        guard !markerView.isHidden else { return }
        let side = Self.markerSide(cell: cell)
        let lead =
            offset + 2
            - Self.markerTuck(
                cell: cell,
                ink: identifierInkWidth,
                collapsed: collapse != nil
            )
        let across = ((horizontal ? bounds.height : bounds.width) - side) / 2
        let rect =
            horizontal
            ? CGRect(x: lead, y: across, width: side, height: side)
            : CGRect(x: across, y: lead, width: side, height: side)
        markerView.frame = backingAlignedRect(
            rect,
            options: .alignAllEdgesNearest
        )
    }

    /// The Space's name as announced: the held frames where it is
    /// held, the temporary one where it is temporary, the plain one
    /// otherwise. The window count stays last.
    func spaceName(_ space: SpaceID, windows: Int) -> String {
        guard case .tilingOff = marker else {
            return stateName(space, windows: windows)
        }
        return L(
            "space_bar.item.ax.tiling_off",
            "Tiling off, %1$@",
            stateName(space, windows: windows)
        )
    }

    /// The sentence for the held or temporary state alone.
    private func stateName(_ space: SpaceID, windows: Int) -> String {
        if marker?.spaceState == .temporary {
            return L(
                "space_bar.item.ax.temporary",
                "Space %1$@, temporary, windows: %2$d",
                space.raw,
                windows
            )
        }
        guard let held else {
            return L(
                "space_bar.item.ax.space",
                "Space %1$@, windows: %2$d",
                space.raw,
                windows
            )
        }
        if let profile = held.profileName {
            return profileSentence(space, held, profile, windows)
        }
        guard let origin = held.originName else {
            return L(
                "space_bar.item.ax.held",
                "Space %1$@, held from %2$@, not saved, "
                    + "windows: %3$d",
                space.raw,
                held.screenName,
                windows
            )
        }
        return L(
            "space_bar.item.ax.held_renumbered",
            "Space %1$@, held from %2$@, where it was Space %3$@, "
                + "not saved, windows: %4$d",
            space.raw,
            held.screenName,
            origin.raw,
            windows
        )
    }

    /// A Space held from a saved profile names it with its screen.
    private func profileSentence(
        _ space: SpaceID,
        _ held: Held,
        _ profile: String,
        _ windows: Int
    ) -> String {
        guard let origin = held.originName else {
            return L(
                "space_bar.item.ax.held_profile",
                "Space %1$@, held from %2$@ on %3$@, not saved, "
                    + "windows: %4$d",
                space.raw,
                profile,
                held.screenName,
                windows
            )
        }
        return L(
            "space_bar.item.ax.held_profile_renumbered",
            "Space %1$@, held from %2$@ on %3$@, where it was "
                + "Space %4$@, not saved, windows: %5$d",
            space.raw,
            profile,
            held.screenName,
            origin.raw,
            windows
        )
    }
}
