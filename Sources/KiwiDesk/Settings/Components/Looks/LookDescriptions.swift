import KiwiDeskCore

/// The bundled looks' one-line descriptions (#1684). Where the
/// card's own name does not hint at the look's reference, the line
/// names it (owner, 2026-09-26, 2026-12-18): a proper name,
/// interpolated as a value so every locale can translate the frame
/// around it. Glass, the default, names itself (2026-09-29).
/// Keyed by the bundled name, which is not localized — like a
/// palette's (`LookDescriptionsTests` covers every bundled name).
enum LookDescriptions {
    /// The caption under a bundled look's card, or nil: what the
    /// look does, then what it resembles or a saying, as the picture
    /// is too small to carry the first half alone (owner ruling
    /// 2026-09-28, #1720).
    @MainActor static func caption(for name: String) -> String? {
        switch name {
        case LookCatalog.defaultName:
            return L(
                "looks.description.glass",
                "KiwiDesk's own look, in Liquid Glass"
            )
        case "Kiwi 11":
            return L(
                "looks.description.kiwi_11",
                "Solid dark bottom bar, rise and shine"
            )
        case "KiwiOS 09":
            return L(
                "looks.description.kiwios_09",
                "Thin and flat, easy on the eye"
            )
        case "Tiler":
            return L(
                "looks.description.tiler",
                "Boxed and monospaced, like %1$@",
                "Hyprland"
            )
        case "Pill":
            return L(
                "looks.description.pill",
                "Rounded and floating, like %1$@",
                "Barik"
            )
        case "Sakura":
            return L(
                "looks.description.sakura",
                "Soft, with a floating dock, like %1$@",
                "iPadOS"
            )
        default:
            return nil
        }
    }
}
