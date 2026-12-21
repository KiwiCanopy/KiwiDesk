import Foundation

/// The exported look file crosses in MEMORY (#1740): it is never
/// rewritten, so no stamp ends its crossing, as the palette
/// sidecar's shelving (profiles-looks.md). Each entry lifts a file below
/// `to` with the step that renamed a look path at that format; a
/// `LookDocument.currentFormat` bump owes an entry lifting to it
/// (`LookExportStepsCensusTests`).
extension ConfigMigration {
    static let lookExportSteps: [(to: Int, step: @Sendable (Data) -> Data?)] =
        [
            (to: 2, step: migratingShelfGlideOntoExpand),
            (to: 3, step: migratingRetiredDragLook),
            (to: 4, step: migratingInstantDurationsOntoToggles),
            (to: 5, step: migratingLookPaceOut),
            (to: 6, step: migratingHandleStampLookExport),
            (to: 7, step: migratingKiwi11Export),
            (to: 8, step: migratingLookColorsExport),
        ]

    /// The 6.3.0 look names and Kiwi 11's solid bar (#3927), one
    /// format for both.
    @Sendable
    private static func migratingKiwi11Export(_ data: Data) -> Data? {
        let named = migratingLookNamesExport(data)
        return migratingSolidTaskbarExport(named ?? data) ?? named
    }

    /// `data`, written at `format`, with every step above it applied.
    static func crossingLookExport(_ data: Data, from format: Int) -> Data {
        var bytes = data
        for entry in lookExportSteps where format < entry.to {
            bytes = entry.step(bytes) ?? bytes
        }
        return bytes
    }
}
