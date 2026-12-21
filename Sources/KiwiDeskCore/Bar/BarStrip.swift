import CoreGraphics

/// Whether a bar draws at all (#242, #4018): the filter both bar
/// managers' `sync` apply and the guard every bar overlay's `show`
/// takes, so the strips floats keep clear of are those painted.
enum BarStrip {
    static func draws(items: some Collection, strip: CGRect) -> Bool {
        !items.isEmpty && strip.width >= 1 && strip.height >= 1
    }
}
