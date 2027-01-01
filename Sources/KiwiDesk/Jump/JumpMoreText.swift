import KiwiDeskCore

/// The words of More windows (#4539): its line, what VoiceOver hears
/// of it and the footer's ↩ while it is selected.
@MainActor
enum JumpMoreText {
    static var header: String { L("jump.section.more", "More windows") }

    /// The line as VoiceOver names it.
    static func label(_ count: Int) -> String {
        L("bar.peek.more", "More windows: %1$d", count)
    }

    static func state(open: Bool) -> String {
        open
            ? L("settings.disclosure.ax_expanded", "expanded")
            : L("settings.disclosure.ax_collapsed", "collapsed")
    }

    /// The line as a step onto it announces it.
    static func spoken(_ count: Int, open: Bool) -> String {
        joined(label(count), state(open: open))
    }

    /// What opening or closing it announces: the state, then the row
    /// the selection went to, where it left the line.
    static func toggled(_ count: Int, open: Bool, selection: String?)
        -> String
    {
        selection.map { joined(state(open: open), $0) }
            ?? spoken(count, open: open)
    }

    private static func joined(_ first: String, _ second: String) -> String {
        L("jump.more.ax.pair", "%1$@, %2$@", first, second)
    }

    /// What ↩ does on the line.
    static func footer(open: Bool) -> String {
        open
            ? L("jump.footer.collapse", "%1$@ Collapse", "↩")
            : L("jump.footer.expand", "%1$@ Expand", "↩")
    }
}
