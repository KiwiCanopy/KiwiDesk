/// The records of what ⌘Q, ⌘H and ⌘M do, beside `close_window`
/// (#4528).
extension APIReference {
    static let appActRecords: [String: APIRecord] = [
        KiwiCore.minimizeWindowCommand: APIRecord(
            "Minimizes the focused or named window; success means "
                + "asked.",
            .window("window", optional: true)
        ),
        KiwiCore.unminimizeWindowCommand: APIRecord(
            "Brings a minimized window back without going to it; "
                + "success means asked.",
            .window("window")
        ),
        KiwiCore.quitAppCommand: APIRecord(
            "Asks an app to quit, never forcing it; success means "
                + "asked.",
            .text("bundle_id")
        ),
        KiwiCore.hideAppCommand: APIRecord(
            "Hides an app; success means asked.",
            .text("bundle_id")
        ),
        KiwiCore.unhideAppCommand: APIRecord(
            "Shows a hidden app again without going to it; success "
                + "means asked.",
            .text("bundle_id")
        ),
    ]
}
