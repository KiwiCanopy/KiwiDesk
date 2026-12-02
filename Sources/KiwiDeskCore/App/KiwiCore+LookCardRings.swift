import AppKit

/// A look picker card's focus rings over its desk (#3777).
extension KiwiCore {
    /// The rings `desk`'s windows wear in `settings`, by the live
    /// rule and drawn by the live ring's layers (#3777). Nil where
    /// the look draws none.
    public func lookCardRings(
        on desk: LookCardDesk,
        wearing settings: TilingSettings
    ) -> LookCardRingsView? {
        let style = settings.borderStyle
        let specs = Self.borderSpecs(
            style: style,
            focused: desk.windows.first(where: \.focused)?.id,
            slots: desk.windows.map { ($0.id, $0.frame) },
            overlays: [],
            fillsDisplay: [],
            isMonocle: activeSpace?.mode == .monocle,
            focusedRingSuppressed: false,
            sheen: style.sheen
        )
        guard !specs.isEmpty else { return nil }
        let view = LookCardRingsView(screen: desk.screen)
        for spec in specs { view.add(spec) }
        return view
    }
}
