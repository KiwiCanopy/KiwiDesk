/// Display order of the Mouse & Trackpad page's settings, one list
/// per card (#4152 ▸ lane 5a, `MouseTrackpadCensusRenderTests`). The
/// picture entries are no settings and carry no row. Only `trackpad`'s
/// foot is drawn from its list; the others record membership, for the
/// census and search, and editing one moves nothing on screen.
enum MouseTrackpadRowOrder {
    static let mouse: [SettingKey] = [
        .shortcuts(.scrollNaturalMouse),
        .shortcuts(.gestureBindings),
    ]

    static let trackpad: [SettingKey] = [
        .shortcuts(.scrollNaturalTrackpad),
        .shortcuts(.scrollLongSwipes),
        .shortcuts(.scrollStepLength),
    ]

    static let hoverFocus: [SettingKey] = [
        .behaviour(.mouseHoverFocus)
    ]

    /// Behind the card's options row.
    static let hoverFocusMore: [SettingKey] = [
        .behaviour(.mouseHoverFocusDelay)
    ]

    static let followsFocus: [SettingKey] = [
        .behaviour(.mouseFollowsFocus)
    ]
}
