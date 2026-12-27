/// The SF Symbol each of KiwiDesk's nouns is pictured by. One copy,
/// since the surfaces that draw a noun must agree on its picture;
/// a hand-typed twin reds in `ConceptSymbolTests`.
public enum ConceptSymbol {
    /// A macOS Desktop.
    public static let desktop = "rectangle.stack"
    /// A KiwiDesk Space.
    public static let space = "squares.below.rectangle"
    /// One physical screen.
    public static let screen = "display"
    /// The screens as a set, or another screen than this one.
    public static let screens = "display.2"
    /// Layouts in general; one layout wears `LayoutMode.symbol`.
    public static let layout = "rectangle.3.group"
}
