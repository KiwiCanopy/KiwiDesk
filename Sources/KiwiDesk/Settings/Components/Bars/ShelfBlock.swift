import KiwiDeskCore

/// A block in Each bar and Pocket, whose name VoiceOver hears with
/// each of its controls ("Space Bar, Show").
enum ShelfBlock {
    case spaceBar
    case appBar
    case pocket

    @MainActor var name: String {
        switch self {
        case .spaceBar: L("kiwishelf.bar.space_bar", "Space Bar")
        case .appBar: L("kiwishelf.bar.app_bar", "App Bar")
        case .pocket: L("kiwishelf.bar.pocket", "Pocket")
        }
    }

    @MainActor func spoken(_ control: String) -> String {
        L("kiwishelf.per_screen.control.ax", "%1$@, %2$@", name, control)
    }
}
