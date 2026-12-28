import KiwiDeskCore

/// Why a look or its wallpaper was not stored, in the one wording
/// Settings and the look picker share (#3977).
enum LookFailures {
    /// A write refused by an unreadable or newer library.
    @MainActor static var library: String {
        L(
            "looks.save_failed",
            "KiwiDesk can't write your saved looks — they may come "
                + "from a newer KiwiDesk."
        )
    }

    @MainActor static var export: String {
        L(
            "looks.export_failed",
            "KiwiDesk couldn't export this look."
        )
    }

    @MainActor static var wallpaper: String {
        L(
            "looks.wallpaper.unreadable",
            "KiwiDesk couldn't keep that wallpaper."
        )
    }

    /// What a failed copy says: a picture that could not be read, or a
    /// library that could not be written.
    @MainActor static func copy(_ error: any Error) -> String {
        error is WallpaperLibrary.Refusal
            ? wallpaper : library
    }

    @MainActor static var drawing: String {
        L(
            "looks.wallpaper.own_failed",
            "KiwiDesk couldn't draw this look's wallpaper."
        )
    }
}
