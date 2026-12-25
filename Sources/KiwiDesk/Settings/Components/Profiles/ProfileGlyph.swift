/// The SF Symbol for a profile, one copy for every Settings surface
/// that draws one (#4152 ▸ owner, 2026-12-25). `IconCatalog` keeps
/// its own literal: that is the list users pick from.
enum ProfileGlyph {
    static let symbol = "square.stack.3d.up"
    /// For something that is not in every profile.
    static let partial = "square.stack.3d.up.fill"
}
