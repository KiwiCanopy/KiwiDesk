/// What saving a copy of a shipped look left in progress or to show
/// (#3925), on the model: a drawing takes seconds, and a user who
/// leaves the page and comes back still meets its cue and outcome.
struct LookCopies {
    /// The shipped looks whose own wallpaper is being drawn.
    var drawing: Set<String> = []
    /// The new copy whose rename opens next.
    var rename: NameEditRequest?
    /// The copy put on instead of saving another, to scroll to.
    var worn: String?
    /// Why a wallpaper action stored nothing.
    var notice: WallpaperNotice?
}
