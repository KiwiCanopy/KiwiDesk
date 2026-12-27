import KiwiDeskCore

/// Why a palette action did nothing, `LookFailures`' twin (#4387).
@MainActor
enum PaletteFailures {
    /// A write refused by an unwritable or newer library.
    static var library: String {
        L(
            "palettes.save_failed",
            "KiwiDesk can't write your saved palettes — they may come "
                + "from a newer KiwiDesk."
        )
    }

    static var export: String {
        L(
            "palettes.export_failed",
            "KiwiDesk couldn't export this palette."
        )
    }

    static var notAPalette: String {
        L(
            "palettes.import_failed",
            "That file isn't a KiwiDesk palette."
        )
    }

    /// Runs `write`, answering nil when it went through, else the
    /// sentence for its error: `sentence`, or that a file is no
    /// palette.
    static func reason(
        _ sentence: String,
        _ write: () throws -> some Any
    ) -> String? {
        do {
            _ = try write()
            return nil
        } catch PaletteStore.StoreError.invalidFile {
            return notAPalette
        } catch {
            return sentence
        }
    }
}
