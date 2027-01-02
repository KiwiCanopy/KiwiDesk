extension JumpKey {
    /// Whether a held key goes on acting (#2897, #4343): a move does,
    /// as Esc and Tab do; a pick, or a key that changes something,
    /// acts on its fresh press alone.
    var repeats: Bool {
        switch self {
        case .step, .page, .side, .stepLineup, .stepScope, .escape,
            .clipboard(.span), .clipboard(.fileType):
            true
        case .pick, .swapHere, .quick, .quickSwap, .newWindow, .follow,
            .followLineup, .quickLineup, .openSpace, .leaveSpace, .pickUp,
            .act, .keep,
            .settings,
            .swallow, .dead, .clipboard(.pick), .clipboard(.quick),
            .clipboard(.delete), .clipboard(.favorite), .clipboard(.undo):
            false
        }
    }
}
