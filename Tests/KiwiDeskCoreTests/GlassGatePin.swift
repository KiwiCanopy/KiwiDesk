@testable import KiwiDeskCore

extension LiquidGlassGate {
    /// Runs `body` with Reduce transparency and Increase Contrast
    /// read as given, for this test's task only, so a suite running
    /// beside it never reads the pin (#3898's 6.2.0 release-run
    /// race). nil keeps the read already in force.
    static func pinning<T>(
        reduce: Bool? = nil,
        contrast: Bool? = nil,
        _ body: () throws -> T
    ) rethrows -> T {
        try $reducePin.withValue(reduce ?? reducePin) {
            try $contrastPin.withValue(
                contrast ?? contrastPin,
                operation: body
            )
        }
    }
}
