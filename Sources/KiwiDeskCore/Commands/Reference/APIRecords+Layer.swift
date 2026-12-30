import Foundation

extension APIReference {
    /// The `layer.*` verbs (#4367).
    static let layerRecords: [String: APIRecord] = [
        "add": APIRecord(
            "Adds a keybinding layer to every profile, or joins the "
                + "shared one by that name; saved at once.",
            .text("name"),
            .text("icon", optional: true)
        ),
        "rename": APIRecord(
            "Renames a keybinding layer, in every profile that shares "
                + "it, and the shortcuts that switch to it; saved at once.",
            .text("name"),
            .text("new_name")
        ),
        "set_icon": APIRecord(
            "Sets a layer's icon, in every profile that shares it: an SF "
                + "Symbol or a short text, empty for none; saved at once.",
            .text("name"),
            .text("icon")
        ),
        "delete": APIRecord(
            "Deletes a layer with its shortcuts, from the live profile "
                + "or every one; saved at once.",
            .text("name"),
            .choice("reach", EditReach.self, optional: true)
        ),
    ]
}
